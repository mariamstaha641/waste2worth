-- =====================================================================
-- 03_views.sql : derived attributes + dashboard views + alert functions
-- Views run with the caller's permissions (security_invoker) so RLS applies.
-- =====================================================================

-- Derived: Inventory.Days_to_Expiry + expiry alert (FR 1)
create or replace view v_inventory_status with (security_invoker = on) as
select i.*,
       fi.name  as food_item,
       fc.name  as category,
       b.name   as branch,
       (i.expiry_date - current_date)                      as days_to_expiry,
       case when i.expiry_date <  current_date      then 'expired'
            when i.expiry_date <= current_date + 2  then 'critical'
            when i.expiry_date <= current_date + 5  then 'warning'
            else 'ok' end                                  as expiry_alert
from inventory i
join food_item fi using (food_item_id)
join food_category fc using (category_id)
join branch b using (branch_id);

-- Derived: Waste_Analysis.total_waste_quantity
create or replace view v_waste_analysis with (security_invoker = on) as
select wa.*,
       coalesce(sum(w.quantity), 0) as total_waste_quantity,
       count(w.waste_id)            as waste_records
from waste_analysis wa
left join analyzed_in ai using (analysis_id)
left join waste_record w using (waste_id)
group by wa.analysis_id;

-- Derived: Carbon_Report.total_CO2_Emission (kg CO2e of the wasted food)
create or replace view v_carbon_report with (security_invoker = on) as
select cr.*,
       round(coalesce(sum(w.quantity * fc.co2_factor_kg), 0), 2) as total_co2_emission_kg
from carbon_report cr
left join analyzed_in ai on ai.analysis_id = cr.analysis_id
left join waste_record w using (waste_id)
left join inventory i using (inventory_id)
left join food_item fi using (food_item_id)
left join food_category fc using (category_id)
group by cr.report_id;

-- Dashboard: waste per branch per month
create or replace view v_waste_by_branch_month with (security_invoker = on) as
select b.branch_id, b.name as branch, o.name as organization,
       date_trunc('month', w.waste_date)::date as month,
       sum(w.quantity) as wasted_kg,
       count(*)        as records
from waste_record w
join inventory i using (inventory_id)
join branch b on b.branch_id = i.branch_id
join organization o using (org_id)
group by 1,2,3,4;

-- Dashboard: waste by category and reason
create or replace view v_waste_by_category with (security_invoker = on) as
select fc.name as category, w.waste_reason,
       sum(w.quantity) as wasted_kg,
       round(sum(w.quantity * fc.co2_factor_kg), 2) as co2_kg
from waste_record w
join inventory i using (inventory_id)
join food_item fi using (food_item_id)
join food_category fc using (category_id)
group by 1,2;

-- Dashboard: rescued food (delivered donations) and CO2 avoided
create or replace view v_rescue_impact with (security_invoker = on) as
select date_trunc('month', d.donation_date)::date as month,
       sum(di.quantity)                              as rescued_kg,
       round(sum(di.quantity * fc.co2_factor_kg), 2) as co2_avoided_kg,
       count(distinct d.donation_id)                 as donations,
       count(distinct da.charity_id)                 as charities_served
from donation d
join donation_item di using (donation_id)
join inventory i using (inventory_id)
join food_item fi using (food_item_id)
join food_category fc using (category_id)
left join donation_allocation da on da.donation_id = d.donation_id and da.status in ('accepted','completed')
where d.status = 'delivered'
group by 1;

-- Dashboard: KPI tiles
create or replace view v_kpis with (security_invoker = on) as
select
  (select coalesce(sum(quantity),0) from waste_record)                                    as total_waste_kg,
  (select coalesce(sum(rescued_kg),0) from v_rescue_impact)                               as total_rescued_kg,
  (select coalesce(sum(co2_avoided_kg),0) from v_rescue_impact)                           as total_co2_avoided_kg,
  (select count(*) from inventory where expiry_date between current_date and current_date + 3) as items_expiring_soon,
  (select count(*) from donation where status = 'available')                              as open_donations,
  (select count(*) from charity_profile where verification_status = 'verified')          as verified_charities,
  (select count(*) from organization)                                                      as organizations;

-- Forecast accuracy (Objective 4: error <= 20%)
create or replace view v_forecast_accuracy with (security_invoker = on) as
select model_version,
       count(*) as forecasts,
       round(avg(abs(predicted_quantity - actual_quantity) / nullif(actual_quantity,0)) * 100, 2) as mape_pct
from demand_forecast
where actual_quantity is not null
group by model_version;

-- ---------------------------------------------------------------------
-- FR 4: suggest discounts for items close to expiry
--   <=1 day: 50%, <=2 days: 30%, <=4 days: 15%
-- ---------------------------------------------------------------------
create or replace function public.suggest_discounts()
returns integer language plpgsql security invoker as $$
declare n integer;
begin
  insert into price_discount (percentage, original_price, start_date, end_date, status, inventory_id)
  select case when i.expiry_date - current_date <= 1 then 50
              when i.expiry_date - current_date <= 2 then 30
              else 15 end,
         i.unit_price, current_date, i.expiry_date, 'suggested', i.inventory_id
  from inventory i
  where i.quantity > 0 and i.unit_price > 0
    and i.expiry_date between current_date and current_date + 4
    and not exists (select 1 from price_discount p
                    where p.inventory_id = i.inventory_id and p.status in ('suggested','approved'));
  get diagnostics n = row_count;
  return n;
end $$;

-- ---------------------------------------------------------------------
-- FR 3: detect unusual waste spikes (day total > mean + 2*stddev of last 30 days)
-- ---------------------------------------------------------------------
create or replace function public.detect_waste_spikes()
returns table (branch_id bigint, waste_date date, wasted numeric, threshold numeric)
language sql stable security invoker as $$
  with daily as (
    select i.branch_id, w.waste_date, sum(w.quantity) as wasted
    from waste_record w join inventory i using (inventory_id)
    where w.waste_date >= current_date - 30
    group by 1,2
  ), stats as (
    select branch_id, avg(wasted) as mu, coalesce(stddev_samp(wasted),0) as sd from daily group by 1
  )
  select d.branch_id, d.waste_date, d.wasted, round(s.mu + 2*s.sd, 2)
  from daily d join stats s using (branch_id)
  where d.wasted > s.mu + 2*s.sd and d.waste_date >= current_date - 1;
$$;

-- ---------------------------------------------------------------------
-- FR 5: rank charities for a donation
--   score = 40 category need + 35 distance + 25 capacity
-- ---------------------------------------------------------------------
create or replace function public.match_charities(p_donation_id bigint)
returns table (charity_id bigint, charity text, distance_km numeric, score numeric)
language sql stable security invoker as $$
  with d as (
    select b.latitude as lat, b.longitude as lng,
           array_agg(distinct fc.name) as cats, sum(di.quantity) as qty
    from donation dn
    join branch b using (branch_id)
    join donation_item di using (donation_id)
    join inventory i using (inventory_id)
    join food_item fi using (food_item_id)
    join food_category fc using (category_id)
    where dn.donation_id = p_donation_id
    group by b.latitude, b.longitude
  ), c as (
    select cp.*,
           round((6371 * acos(least(1, cos(radians(d.lat))*cos(radians(cp.latitude))*cos(radians(cp.longitude)-radians(d.lng))
                 + sin(radians(d.lat))*sin(radians(cp.latitude)))))::numeric, 2) as km,
           d.cats, d.qty
    from charity_profile cp, d
    where cp.verification_status = 'verified' and cp.latitude is not null
  )
  select charity_id, name, km,
         round(
           40 * (case when cardinality(cats) = 0 then 0
                      else (select count(*) from unnest(cats) x where x = any(needed_categories))::numeric / cardinality(cats) end)
         + 35 * greatest(0, 1 - km / 30)
         + 25 * least(1, coalesce(beneficiary_capacity,0) / greatest(qty,1))
         , 2) as score
  from c
  order by score desc;
$$;
