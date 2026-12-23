-- =====================================================================
-- 13_dashboard.sql : everything the in-app dashboard shows for one branch
-- and one period, in one call (fast, consistent numbers on every card).
--   p_days = 1 (today), 7 (this week) or 30 (this month)
-- Runs as the calling user, so Row Level Security still applies.
-- =====================================================================
create or replace function public.dashboard_summary(p_branch bigint, p_days int default 7)
returns jsonb language sql stable security invoker set search_path = public as $$
with prm as (
  select greatest(p_days, 1) as days,
         current_date - (greatest(p_days, 1) - 1) as d_from,
         current_date - (2 * greatest(p_days, 1) - 1) as prev_from,
         current_date - greatest(p_days, 1) as prev_to,
         greatest(p_days, 7) as series_days
),
w as (   -- waste of this branch with category and CO2 factor
  select wr.waste_id, wr.waste_date, wr.quantity, wr.waste_reason, fi.name as item, i.unit,
         fc.name as category, wr.quantity * fc.co2_factor_kg as co2
  from waste_record wr
  join inventory i using (inventory_id)
  join food_item fi using (food_item_id)
  join food_category fc using (category_id)
  where i.branch_id = p_branch
),
dn as (  -- donations of this branch with their items
  select d.donation_id, d.donation_date, d.status, sum(di.quantity) as qty,
         sum(di.quantity * fc.co2_factor_kg) as co2
  from donation d
  join donation_item di using (donation_id)
  join inventory i using (inventory_id)
  join food_item fi using (food_item_id)
  join food_category fc using (category_id)
  where d.branch_id = p_branch
  group by d.donation_id, d.donation_date, d.status
),
stock as (
  select count(*) as batches, coalesce(sum(quantity), 0) as qty
  from inventory where branch_id = p_branch and quantity > 0 and expiry_date >= current_date
)
select jsonb_build_object(
  'period_days', (select days from prm),
  'from', (select d_from from prm),
  'kpis', jsonb_build_object(
    'stock_batches', (select batches from stock),
    'stock_qty', (select qty from stock),
    'waste_kg', (select coalesce(sum(quantity), 0) from w, prm where waste_date >= d_from),
    'waste_prev_kg', (select coalesce(sum(quantity), 0) from w, prm where waste_date between prev_from and prev_to),
    'waste_co2_kg', (select round(coalesce(sum(co2), 0), 1) from w, prm where waste_date >= d_from),
    'donations', (select count(*) from dn, prm where donation_date::date >= d_from and status <> 'cancelled'),
    'rescued_kg', (select coalesce(sum(qty), 0) from dn, prm where donation_date::date >= d_from and status = 'delivered'),
    'rescued_prev_kg', (select coalesce(sum(qty), 0) from dn, prm where donation_date::date between prev_from and prev_to and status = 'delivered'),
    'co2_avoided_kg', (select round(coalesce(sum(co2), 0), 1) from dn, prm where donation_date::date >= d_from and status = 'delivered'),
    'rescued_all_kg', (select coalesce(sum(qty), 0) from dn where status = 'delivered'),
    'co2_avoided_all_kg', (select round(coalesce(sum(co2), 0), 1) from dn where status = 'delivered')
  ),
  'waste_series', (
    select coalesce(jsonb_agg(jsonb_build_object('date', g::date, 'kg', coalesce(x.kg, 0)) order by g), '[]')
    from prm, generate_series(current_date - (series_days - 1), current_date, interval '1 day') g
    left join (select waste_date, sum(quantity) kg from w group by waste_date) x on x.waste_date = g::date
  ),
  'waste_by_category', (
    select coalesce(jsonb_agg(jsonb_build_object('category', category, 'kg', kg, 'co2', co2) order by kg desc), '[]')
    from (select category, sum(quantity) kg, round(sum(co2), 1) co2 from w, prm where waste_date >= d_from group by category) c
  ),
  'waste_by_reason', (
    select coalesce(jsonb_agg(jsonb_build_object('reason', waste_reason, 'kg', kg) order by kg desc), '[]')
    from (select waste_reason, sum(quantity) kg from w, prm where waste_date >= d_from group by waste_reason) r
  ),
  'forecast', (   -- next 7 days, deployed Decision Tree model (dt-v1)
    select coalesce(jsonb_agg(jsonb_build_object('date', forecast_date, 'qty', qty) order by forecast_date), '[]')
    from (select forecast_date, round(sum(predicted_quantity), 1) qty
          from demand_forecast where branch_id = p_branch and model_version = 'dt-v1'
            and forecast_date between current_date and current_date + 6
          group by forecast_date) f
  ),
  'forecast_by_category', (
    select coalesce(jsonb_agg(jsonb_build_object('category', category, 'per_day', per_day) order by per_day desc), '[]')
    from (select fc.name as category, round(sum(df.predicted_quantity) / greatest(count(distinct df.forecast_date), 1), 1) per_day
          from demand_forecast df join food_item fi using (food_item_id) join food_category fc using (category_id)
          where df.branch_id = p_branch and df.model_version = 'dt-v1'
            and df.forecast_date between current_date and current_date + 6
          group by fc.name) fcat
  ),
  'activity', (   -- latest things that happened in this branch
    select coalesce(jsonb_agg(a order by a->>'at' desc), '[]') from (
      select jsonb_build_object('type', type, 'at', at, 'title', title, 'qty', qty, 'unit', unit, 'status', status) a
      from (
        (select 'waste' as type, waste_date::timestamptz + make_interval(secs => waste_id % 86400) as at,
                item as title, quantity as qty, unit, waste_reason as status
         from w order by waste_date desc, waste_id desc limit 6)
        union all
        (select 'stock', i.received_date::timestamptz + make_interval(secs => i.inventory_id % 86400), fi.name, i.quantity, i.unit, null
         from inventory i join food_item fi using (food_item_id)
         where i.branch_id = p_branch order by i.received_date desc, i.inventory_id desc limit 6)
        union all
        (select 'donation', donation_date, 'DON-' || donation_id, qty, 'kg', status
         from dn order by donation_date desc limit 6)
      ) u
      order by at desc limit 8
    ) s
  )
);
$$;

grant execute on function public.dashboard_summary(bigint, int) to authenticated;
