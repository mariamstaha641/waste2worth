-- =====================================================================
-- 14_forecast_week.sql : 7-day demand forecast for the dashboard.
-- Uses the deployed Decision Tree (ml_daily_demand) with the inputs that
-- really change day to day:
--   * weather  – passed in by the app from a free weather forecast
--                (Sunny / Cloudy / Rainy / Hot), 'Sunny' if unknown
--   * promotion – 'Yes' for a category that has an approved discount
--                 running on that day in this branch
-- Also returns the "normal day" figure (Sunny, no promotion) so the app
-- can explain why a day is higher or lower.
-- =====================================================================
create or replace function public.forecast_week(p_branch bigint, p_weather text[] default null)
returns jsonb language sql stable security invoker set search_path = public as $$
with b as (
  select public.business_type_for(o.type) as business
  from branch br join organization o using (org_id) where br.branch_id = p_branch
),
days as (
  select current_date + i as d, i,
         coalesce(nullif(p_weather[i + 1], ''), 'Sunny') as weather
  from generate_series(0, 6) i
),
cats as (select category_id, name from food_category),
promo as (
  select distinct dd.d, fi.category_id
  from days dd
  join price_discount pd on pd.status = 'approved' and dd.d between pd.start_date and pd.end_date
  join inventory i on i.inventory_id = pd.inventory_id and i.branch_id = p_branch
  join food_item fi using (food_item_id)
),
calc as (
  select dd.d, dd.weather, c.name as category,
         (p.category_id is not null) as promo,
         round(public.ml_daily_demand(b.business, c.name, null, null, public.category_storage_temp(c.name),
               case when p.category_id is not null then 'Yes' else 'No' end, dd.weather,
               extract(month from dd.d)::int, extract(isodow from dd.d)::int - 1), 1) as qty,
         round(public.ml_daily_demand(b.business, c.name, null, null, public.category_storage_temp(c.name),
               'No', 'Sunny', extract(month from dd.d)::int, extract(isodow from dd.d)::int - 1), 1) as normal
  from days dd cross join cats c cross join b
  left join promo p on p.d = dd.d and p.category_id = c.category_id
)
select jsonb_build_object(
  'model', 'Decision Tree dt-v1 (13.1% error on test data)',
  'days', (select jsonb_agg(jsonb_build_object(
              'date', d, 'weather', weather, 'total', total, 'normal', normal,
              'promo_categories', promo_cats, 'categories', cats) order by d)
           from (select d, weather, sum(qty) total, sum(normal) normal,
                        coalesce(jsonb_agg(category) filter (where promo), '[]') promo_cats,
                        jsonb_agg(jsonb_build_object('category', category, 'qty', qty) order by qty desc) cats
                 from calc group by d, weather) x)
);
$$;
grant execute on function public.forecast_week(bigint, text[]) to authenticated;
