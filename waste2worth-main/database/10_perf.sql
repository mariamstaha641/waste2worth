-- 10_perf.sql : performance fix found in testing (TC-NFR4-01).
-- v_inventory_ai: the demand and sales steps are now MATERIALIZED so the
-- decision-tree expression is computed once per batch instead of being
-- copied into every place that uses it (2.6 s → see testing/README.md).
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
-- Ask the Chef: halal flag and ingredient text are stored once per recipe
-- instead of being recomputed on every search (TC-NFR1-03).
-- ---------------------------------------------------------------------
alter table recipe add column if not exists halal boolean;
alter table recipe add column if not exists ing_text text;
update recipe set halal = public.recipe_is_halal(name, ingredients),
                  ing_text = lower(array_to_string(ingredients, ' | '));
create index if not exists idx_recipe_halal on recipe (halal);

create or replace function public.suggest_recipes(p_have text[], p_limit int default 8, p_max_minutes int default null,
                                                  p_tag text default null, p_halal boolean default true)
returns table (recipe_id bigint, name text, minutes int, n_ingredients smallint, rating_avg numeric, rating_count int,
               matched text[], missing text[], match_pct numeric, score numeric)
language sql stable security invoker as $$
  with have as (
    select distinct lower(trim(h)) as h from unnest(p_have) h where length(trim(h)) > 1
  ),
  hits as (
    select r.recipe_id, ing, have.h
    from recipe r
    cross join lateral unnest(r.ingredients) ing
    join have on position(have.h in r.ing_text) > 0          -- cheap pre-filter
           and ing ~* ('\m' || have.h || '(s|es)?\M')
    where (p_max_minutes is null or r.minutes <= p_max_minutes)
      and (p_tag is null or p_tag = any(r.tags))
      and (not p_halal or r.halal)
  ),
  agg as (
    select recipe_id, array_agg(distinct ing) as matched, count(distinct ing) as n_match, count(distinct h) as n_cover
    from hits group by recipe_id
  )
  select r.recipe_id, r.name, r.minutes, r.n_ingredients, r.rating_avg, r.rating_count,
         a.matched,
         array(select i from unnest(r.ingredients) i where not i = any(a.matched) and not public.is_pantry_staple(i)) as missing,
         round(100.0 * a.n_match / greatest(1, (select count(*) from unnest(r.ingredients) i where not public.is_pantry_staple(i) or i = any(a.matched))), 0) as match_pct,
         round((a.n_cover * 3.0
               + 0.03 * (100.0 * a.n_match / greatest(1, r.n_ingredients))
               - 1.0 * (select count(*) from unnest(r.ingredients) i where not i = any(a.matched) and not public.is_pantry_staple(i))
               + 0.4 * coalesce(r.rating_avg, 0)
               + 0.3 * ln(1 + coalesce(r.rating_count, 0)))::numeric, 2) as score
  from agg a join recipe r using (recipe_id)
  order by score desc, r.rating_count desc nulls last
  limit greatest(1, least(p_limit, 20));
$$;
