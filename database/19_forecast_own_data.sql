-- =====================================================================
-- 19_forecast_own_data.sql – forecasts only for what the branch really uses
-- Before: the demand model ran for every food category, so a brand-new
-- branch with no stock already showed ~500 units a day.
-- Now:
--   * forecast_week() and refresh_forecasts() only use the categories /
--     food items this branch received in the last 60 days
--   * forecast_week() returns 'ready' (false = no stock yet) and
--     'history_days' (days with stock records) so the app can say how
--     much the estimate is based on
-- =====================================================================
create or replace function public.forecast_week(p_branch bigint, p_weather text[] default null)
returns jsonb language sql stable security invoker set search_path = public as $$
with b as (
  select public.business_type_for(o.type) as business
  from branch br join organization o using (org_id) where br.branch_id = p_branch
),
used as (   -- what this branch actually stocks
  select fi.category_id, count(distinct i.received_date) as days_seen
  from inventory i join food_item fi using (food_item_id)
  where i.branch_id = p_branch and i.received_date >= current_date - 60
  group by fi.category_id
),
days as (
  select current_date + i as d, i,
         coalesce(nullif(p_weather[i + 1], ''), 'Sunny') as weather
  from generate_series(0, 6) i
),
cats as (select c.category_id, c.name from food_category c join used u using (category_id)),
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
  'ready', exists (select 1 from used),
  'categories_used', (select count(*) from used),
  'history_days', (select count(distinct received_date) from inventory
                    where branch_id = p_branch and received_date >= current_date - 60),
  'days', coalesce((select jsonb_agg(jsonb_build_object(
              'date', d, 'weather', weather, 'total', total, 'normal', normal,
              'promo_categories', promo_cats, 'categories', cats) order by d)
           from (select d, weather, sum(qty) total, sum(normal) normal,
                        coalesce(jsonb_agg(category) filter (where promo), '[]') promo_cats,
                        jsonb_agg(jsonb_build_object('category', category, 'qty', qty) order by qty desc) cats
                 from calc group by d, weather) x), '[]'::jsonb)
);
$$;
grant execute on function public.forecast_week(bigint, text[]) to authenticated;

-- nightly job: only the food items each branch stocked in the last 60 days
create or replace function public.refresh_forecasts(p_days int default 7)
returns integer language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  delete from demand_forecast where model_version = 'dt-v1' and forecast_date >= current_date;
  with used as (
    select distinct i.branch_id, i.food_item_id
    from inventory i where i.received_date >= current_date - 60
  ),
  per_cat as (   -- how many of the branch's items share a category (the category demand is split between them)
    select u.branch_id, fi.category_id, count(*) as items
    from used u join food_item fi using (food_item_id) group by u.branch_id, fi.category_id
  )
  insert into demand_forecast (forecast_date, period, predicted_quantity, confidence_level, model_version, food_item_id, branch_id)
  select d::date, 'daily',
         round(public.ml_daily_demand(public.business_type_for(o.type), c.name, null, null, public.category_storage_temp(c.name),
                                      'No', 'Sunny', extract(month from d)::int, (extract(isodow from d)::int - 1))
               / greatest(pc.items, 1), 1),
         0.869, 'dt-v1', fi.food_item_id, b.branch_id
  from used u
  join branch b on b.branch_id = u.branch_id and b.status = 'open'
  join organization o using (org_id)
  join food_item fi on fi.food_item_id = u.food_item_id
  join food_category c using (category_id)
  join per_cat pc on pc.branch_id = u.branch_id and pc.category_id = c.category_id
  cross join generate_series(current_date, current_date + (p_days - 1), interval '1 day') d;
  get diagnostics n = row_count;
  return n;
end $$;

select public.refresh_forecasts() as forecasts_written;
