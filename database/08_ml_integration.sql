-- =====================================================================
-- 08_ml_integration.sql : connect the in-database AI models (07_ml_models.sql) to the app data
--   * v_inventory_ai      – live waste-risk prediction for every batch in stock (forecaster -> classifier)
--   * refresh_forecasts() – writes model forecasts into demand_forecast (scheduled daily with pg_cron)
--   * suggest_discounts() – now also uses the AI risk
--   * safety rule         – expired food can never be donated
-- =====================================================================

-- Typical storage temperature per category (medians of the training data)
create or replace function public.category_storage_temp(p_category text)
returns numeric language sql immutable as $$
  select case p_category when 'Bakery' then 22.0 when 'Dairy' then 3.9 when 'Fruits' then 7.9
                         when 'Meat' then 1.9 when 'Prepared Food' then 19.9 when 'Vegetables' then 5.9 else null end
$$;

create or replace function public.business_type_for(p_org_type text)
returns text language sql immutable as $$
  select case p_org_type when 'supermarket' then 'Supermarket' when 'cafeteria' then 'Cafeteria'
                         when 'cloud_kitchen' then 'Cloud Kitchen' else 'Restaurant' end
$$;

-- ---------------------------------------------------------------------
-- Live AI waste risk per batch:
--   1) the forecaster predicts daily demand for the item (category demand / items in category)
--   2) expected sales until expiry = demand x days left (capped by stock)
--   3) the classifier predicts the waste level from stock, expected sales, shelf life, temperature, promotion
-- ---------------------------------------------------------------------
create or replace view v_inventory_ai with (security_invoker = on) as
with base as (
  select s.*,
         public.business_type_for(o.type) as business,
         greatest(s.expiry_date - current_date, 0) + 1 as selling_days,
         (s.expiry_date - s.received_date) as shelf_life,
         public.category_storage_temp(s.category) as temp,
         case when exists (select 1 from price_discount p where p.inventory_id = s.inventory_id and p.status = 'approved')
              then 'Yes' else 'No' end as promo,
         (select count(*) from food_item f2 join food_category c2 using (category_id) where c2.name = s.category) as items_in_category
  from v_inventory_status s
  join branch b on b.branch_id = s.branch_id
  join organization o on o.org_id = b.org_id
  where s.quantity > 0 and s.expiry_date >= current_date
), demand as materialized (
  select base.*,
         public.ml_daily_demand(business, category, null, shelf_life, temp, promo, 'Sunny',
                                extract(month from current_date)::int, (extract(isodow from current_date)::int - 1))
           / greatest(items_in_category, 1) as item_daily_demand
  from base
), sales as materialized (
  select demand.*, least(quantity, round(item_daily_demand * selling_days, 1)) as expected_sold
  from demand
)
select sales.inventory_id, sales.branch_id, sales.food_item, sales.category, sales.quantity, sales.unit, sales.expiry_date,
       sales.days_to_expiry, round(sales.item_daily_demand, 1) as predicted_daily_demand, sales.expected_sold,
       round(sales.quantity - sales.expected_sold, 1) as expected_leftover,
       r.level as ai_waste_risk, r.p_high as ai_high_probability
from sales
cross join lateral public.ml_waste_level(
  business, category, quantity, expected_sold, quantity - expected_sold, shelf_life, temp,
  round(item_daily_demand * selling_days, 1), promo, 'Sunny',
  extract(month from current_date)::int, (extract(isodow from current_date)::int - 1)) r;

-- ---------------------------------------------------------------------
-- Write model forecasts (next p_days days) for every branch and food item
-- ---------------------------------------------------------------------
create or replace function public.refresh_forecasts(p_days int default 7)
returns integer language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  delete from demand_forecast where model_version = 'dt-v1' and forecast_date >= current_date;
  insert into demand_forecast (forecast_date, period, predicted_quantity, confidence_level, model_version, food_item_id, branch_id)
  select d::date, 'daily',
         round(public.ml_daily_demand(public.business_type_for(o.type), c.name, null, null, public.category_storage_temp(c.name),
                                      'No', 'Sunny', extract(month from d)::int, (extract(isodow from d)::int - 1))
               / greatest((select count(*) from food_item f2 where f2.category_id = c.category_id), 1), 1),
         0.869, 'dt-v1', fi.food_item_id, b.branch_id
  from branch b
  join organization o using (org_id)
  cross join food_item fi
  join food_category c using (category_id)
  cross join generate_series(current_date, current_date + (p_days - 1), interval '1 day') d
  where b.status = 'open';
  get diagnostics n = row_count;
  return n;
end $$;

-- ---------------------------------------------------------------------
-- FR 4 + AI: discounts for items expiring within 4 days OR predicted High waste risk within 7 days
-- ---------------------------------------------------------------------
create or replace function public.suggest_discounts()
returns integer language plpgsql security invoker as $$
declare n integer;
begin
  insert into price_discount (percentage, original_price, start_date, end_date, status, inventory_id)
  select case when i.expiry_date - current_date <= 1 then 50
              when i.expiry_date - current_date <= 2 then 30
              when a.ai_waste_risk = 'High' then 25
              else 15 end,
         i.unit_price, current_date, i.expiry_date, 'suggested', i.inventory_id
  from inventory i
  left join v_inventory_ai a using (inventory_id)
  where i.quantity > 0 and i.unit_price > 0
    and (i.expiry_date between current_date and current_date + 4
         or (a.ai_waste_risk = 'High' and i.expiry_date <= current_date + 7))
    and not exists (select 1 from price_discount p
                    where p.inventory_id = i.inventory_id and p.status in ('suggested','approved'));
  get diagnostics n = row_count;
  return n;
end $$;

-- ---------------------------------------------------------------------
-- Food safety: expired food (or food that expires before pickup) cannot be donated
-- ---------------------------------------------------------------------
create or replace function public.check_donation_item_safe()
returns trigger language plpgsql as $$
declare v_exp date; v_qty numeric; v_deadline timestamptz;
begin
  select expiry_date, quantity into v_exp, v_qty from inventory where inventory_id = new.inventory_id;
  select pickup_deadline into v_deadline from donation where donation_id = new.donation_id;
  if v_exp < current_date then
    raise exception 'Expired food cannot be donated (batch expired on %)', v_exp;
  end if;
  if v_exp < v_deadline::date then
    raise exception 'This batch expires on % – before the pickup deadline. Choose an earlier pickup time.', v_exp;
  end if;
  if new.quantity > v_qty then
    raise exception 'Donation quantity (%) is more than the stock (%)', new.quantity, v_qty;
  end if;
  return new;
end $$;
drop trigger if exists trg_donation_item_safe on donation_item;
create trigger trg_donation_item_safe before insert or update on donation_item
  for each row execute function public.check_donation_item_safe();

-- Fill forecasts now and refresh them every night at 03:00 (if pg_cron is available)
select public.refresh_forecasts(7);
do $$
begin
  create extension if not exists pg_cron;
  perform cron.schedule('waste2worth-refresh-forecasts', '0 3 * * *', 'select public.refresh_forecasts(7)');
exception when others then
  raise notice 'pg_cron not available – run select public.refresh_forecasts(7) manually: %', sqlerrm;
end $$;
