-- =====================================================================
-- 15_admin_dashboard.sql : platform-wide monitoring for the admin website.
-- admin_dashboard(from, to, city, org) returns, in one call:
--   kpis (+ previous period), daily series, stock / waste / CO2 breakdowns,
--   donation pipeline, branch comparison, alerts, AI performance,
--   activity log, system health and the filter options.
-- Admins only: the function checks the caller's role first.
-- =====================================================================
create or replace function public.admin_dashboard(
  p_from date default current_date - 29,
  p_to   date default current_date,
  p_city text default null,
  p_org  bigint default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_days int := greatest(p_to - p_from + 1, 1);
  v_prev_from date := p_from - greatest(p_to - p_from + 1, 1);
  v_prev_to date := p_from - 1;
  v jsonb;
begin
  if not exists (select 1 from app_user u join role r using (role_id) where u.user_id = auth.uid() and r.name = 'admin') then
    raise exception 'Only administrators can open the admin dashboard';
  end if;

  with br as (   -- branches inside the filter
    select b.branch_id, b.name as branch, b.city, o.org_id, o.name as org, o.type as org_type
    from branch b join organization o using (org_id)
    where (p_city is null or lower(b.city) = lower(p_city)) and (p_org is null or o.org_id = p_org)
  ),
  w as (
    select wr.waste_date, wr.quantity, wr.waste_reason, fc.name as category, wr.quantity * fc.co2_factor_kg as co2, i.branch_id
    from waste_record wr join inventory i using (inventory_id) join br using (branch_id)
    join food_item fi using (food_item_id) join food_category fc using (category_id)
  ),
  dn as (
    select d.donation_id, d.donation_date, d.status, d.pickup_deadline, d.branch_id,
           sum(di.quantity) as qty, sum(di.quantity * fc.co2_factor_kg) as co2, string_agg(distinct fc.name, ', ') as cats
    from donation d join br using (branch_id)
    left join donation_item di using (donation_id) left join inventory i using (inventory_id)
    left join food_item fi using (food_item_id) left join food_category fc using (category_id)
    group by d.donation_id
  ),
  al as (
    select a.*, dl.status as delivery_status, dl.delivery_time, dl.pickup_time, dl.delivery_id
    from donation_allocation a join dn using (donation_id) left join delivery dl using (allocation_id)
  ),
  per as (select * from dn where donation_date::date between p_from and p_to),
  pw as (select * from w where waste_date between p_from and p_to)
  select jsonb_build_object(
    'range', jsonb_build_object('from', p_from, 'to', p_to, 'days', v_days),
    'kpis', jsonb_build_object(
      'organizations', (select count(distinct org_id) from br),
      'branches', (select count(*) from br),
      'charities_verified', (select count(*) from charity_profile where verification_status = 'verified' and (p_city is null or lower(city) = lower(p_city))),
      'charities_pending', (select count(*) from charity_profile where verification_status = 'pending' and (p_city is null or lower(city) = lower(p_city))),
      'drivers', (select count(*) from app_user u join role r using (role_id) where r.name = 'driver'),
      'users', (select count(*) from app_user),
      'donations', (select count(*) from per where status <> 'cancelled'),
      'donations_prev', (select count(*) from dn where donation_date::date between v_prev_from and v_prev_to and status <> 'cancelled'),
      'delivered', (select count(*) from per where status = 'delivered'),
      'rescued_kg', (select coalesce(sum(qty), 0) from per where status = 'delivered'),
      'rescued_prev_kg', (select coalesce(sum(qty), 0) from dn where donation_date::date between v_prev_from and v_prev_to and status = 'delivered'),
      'waste_kg', (select coalesce(sum(quantity), 0) from pw),
      'waste_prev_kg', (select coalesce(sum(quantity), 0) from w where waste_date between v_prev_from and v_prev_to),
      'co2_avoided_kg', (select round(coalesce(sum(co2), 0), 1) from per where status = 'delivered'),
      'co2_wasted_kg', (select round(coalesce(sum(co2), 0), 1) from pw),
      'active_batches', (select count(*) from inventory i join br using (branch_id) where i.quantity > 0 and i.expiry_date >= current_date),
      'stock_kg', (select coalesce(sum(quantity), 0) from inventory i join br using (branch_id) where i.quantity > 0 and i.expiry_date >= current_date),
      'expiring_3d', (select count(*) from inventory i join br using (branch_id) where i.quantity > 0 and i.expiry_date between current_date and current_date + 3),
      'match_rate_pct', (select round(100.0 * count(*) filter (where exists (select 1 from donation_allocation a where a.donation_id = per.donation_id)) / nullif(count(*), 0), 1)
                         from per where status <> 'cancelled'),
      'acceptance_pct', (select round(100.0 * count(*) filter (where a.status in ('accepted','completed')) / nullif(count(*) filter (where a.status <> 'proposed'), 0), 1)
                         from al a join per using (donation_id)),
      'avg_hours_to_delivery', (select round(avg(extract(epoch from (a.delivery_time - p.donation_date)) / 3600)::numeric, 1)
                                from al a join per p using (donation_id) where a.delivery_time is not null)
    ),
    'series', (
      select coalesce(jsonb_agg(jsonb_build_object('date', g::date,
               'waste', coalesce((select sum(quantity) from w where waste_date = g::date), 0),
               'rescued', coalesce((select sum(qty) from dn where donation_date::date = g::date and status = 'delivered'), 0),
               'donations', (select count(*) from dn where donation_date::date = g::date and status <> 'cancelled')) order by g), '[]')
      from generate_series(p_from, p_to, interval '1 day') g
    ),
    'stock_by_category', (
      select coalesce(jsonb_agg(jsonb_build_object('category', c, 'kg', kg) order by kg desc), '[]') from (
        select fc.name c, sum(i.quantity) kg from inventory i join br using (branch_id)
        join food_item fi using (food_item_id) join food_category fc using (category_id)
        where i.quantity > 0 and i.expiry_date >= current_date group by fc.name) s
    ),
    'waste_by_category', (select coalesce(jsonb_agg(jsonb_build_object('category', category, 'kg', kg, 'co2', co2) order by kg desc), '[]')
                          from (select category, sum(quantity) kg, round(sum(co2), 1) co2 from pw group by category) x),
    'waste_by_reason', (select coalesce(jsonb_agg(jsonb_build_object('reason', waste_reason, 'kg', kg) order by kg desc), '[]')
                        from (select waste_reason, sum(quantity) kg from pw group by waste_reason) x),
    'co2_avoided_by_category', (
      select coalesce(jsonb_agg(jsonb_build_object('category', c, 'co2', co2) order by co2 desc), '[]') from (
        select fc.name c, round(sum(di.quantity * fc.co2_factor_kg), 1) co2
        from per join donation_item di using (donation_id) join inventory i using (inventory_id)
        join food_item fi using (food_item_id) join food_category fc using (category_id)
        where per.status = 'delivered' group by fc.name) x
    ),
    'pipeline', jsonb_build_object(
      'donations', (select coalesce(jsonb_object_agg(status, n), '{}') from (select status, count(*) n from per group by status) x),
      'allocations', (select coalesce(jsonb_object_agg(status, n), '{}') from (select a.status, count(*) n from al a join per using (donation_id) group by a.status) x),
      'deliveries', (select coalesce(jsonb_object_agg(delivery_status, n), '{}') from (select a.delivery_status, count(*) n from al a join per using (donation_id) where a.delivery_status is not null group by a.delivery_status) x)
    ),
    'donations', (
      select coalesce(jsonb_agg(x order by x->>'date' desc), '[]') from (
        select jsonb_build_object('id', p.donation_id, 'date', p.donation_date, 'deadline', p.pickup_deadline, 'status', p.status,
               'qty', p.qty, 'categories', p.cats, 'branch', b.branch, 'org', b.org, 'city', b.city,
               'charity', (select cp.name from donation_allocation a join charity_profile cp using (charity_id) where a.donation_id = p.donation_id order by a.allocation_id desc limit 1),
               'allocation', (select a.status from donation_allocation a where a.donation_id = p.donation_id order by a.allocation_id desc limit 1),
               'score', (select a.match_score from donation_allocation a where a.donation_id = p.donation_id order by a.allocation_id desc limit 1),
               'delivery', (select a.delivery_status from al a where a.donation_id = p.donation_id order by a.allocation_id desc limit 1),
               'overdue', (p.status in ('available','matched') and p.pickup_deadline < now())) x
        from per p join br b using (branch_id)) s
    ),
    'branches', (
      select coalesce(jsonb_agg(x order by (x->>'waste_kg')::numeric desc), '[]') from (
        select jsonb_build_object('branch_id', b.branch_id, 'branch', b.branch, 'org', b.org, 'type', b.org_type, 'city', b.city,
          'waste_kg', coalesce((select sum(quantity) from pw where pw.branch_id = b.branch_id), 0),
          'rescued_kg', coalesce((select sum(qty) from per where per.branch_id = b.branch_id and status = 'delivered'), 0),
          'donations', (select count(*) from per where per.branch_id = b.branch_id and status <> 'cancelled'),
          'stock_kg', coalesce((select sum(quantity) from inventory i where i.branch_id = b.branch_id and i.quantity > 0 and i.expiry_date >= current_date), 0),
          'expiring_3d', (select count(*) from inventory i where i.branch_id = b.branch_id and i.quantity > 0 and i.expiry_date between current_date and current_date + 3),
          'expired_left', (select count(*) from inventory i where i.branch_id = b.branch_id and i.quantity > 0 and i.expiry_date < current_date),
          'high_risk', (select count(*) from v_inventory_ai a where a.branch_id = b.branch_id and a.ai_waste_risk = 'High')) x
        from br b) s
    ),
    'alerts', (
      select coalesce(jsonb_agg(a), '[]') from (
        select jsonb_build_object('level', 'critical', 'kind', 'spike', 'branch', b.branch, 'date', s.waste_date,
                                  'value', round(s.wasted, 1), 'limit', round(s.threshold, 1)) a
        from public.detect_waste_spikes() s join br b using (branch_id)
        union all
        select jsonb_build_object('level', 'warning', 'kind', 'overdue_donation', 'branch', b.branch, 'id', d.donation_id, 'date', d.pickup_deadline)
        from dn d join br b using (branch_id) where d.status in ('available','matched') and d.pickup_deadline < now()
        union all
        select jsonb_build_object('level', 'warning', 'kind', 'stuck_delivery', 'id', dl.tracking_number, 'status', dl.status, 'date', d.pickup_deadline)
        from delivery dl join donation_allocation a using (allocation_id) join dn d using (donation_id)
        where dl.status in ('scheduled','picked_up','in_transit') and d.pickup_deadline < now() - interval '12 hours'
        union all
        select jsonb_build_object('level', 'info', 'kind', 'pending_charities', 'value', count(*))
        from charity_profile where verification_status = 'pending' having count(*) > 0
        union all
        select jsonb_build_object('level', 'warning', 'kind', 'expired_stock', 'branch', b.branch, 'value', count(*))
        from inventory i join br b using (branch_id) where i.quantity > 0 and i.expiry_date < current_date
        group by b.branch having count(*) > 0
        union all
        select jsonb_build_object('level', 'critical', 'kind', 'forecast_stale', 'date', max(created_at))
        from demand_forecast where model_version = 'dt-v1' having max(created_at) < now() - interval '36 hours'
      ) z
    ),
    'ai', jsonb_build_object(
      'risk_distribution', (select coalesce(jsonb_object_agg(ai_waste_risk, n), '{}') from (
          select a.ai_waste_risk, count(*) n from v_inventory_ai a join br using (branch_id) group by a.ai_waste_risk) x),
      'high_risk_kg', (select coalesce(round(sum(a.expected_leftover), 1), 0) from v_inventory_ai a join br using (branch_id) where a.ai_waste_risk = 'High'),
      'expected_leftover_kg', (select coalesce(round(sum(greatest(a.expected_leftover, 0)), 1), 0) from v_inventory_ai a join br using (branch_id)),
      'forecasts_next_7d', (select count(*) from demand_forecast f join br using (branch_id) where f.model_version = 'dt-v1' and f.forecast_date >= current_date),
      'forecast_last_refresh', (select max(created_at) from demand_forecast where model_version = 'dt-v1'),
      'forecast_accuracy', (select coalesce(jsonb_agg(jsonb_build_object('model', model_version, 'n', forecasts, 'mape', mape_pct)), '[]') from v_forecast_accuracy),
      'discounts', (select coalesce(jsonb_object_agg(status, n), '{}') from (
          select pd.status, count(*) n from price_discount pd join inventory i using (inventory_id) join br using (branch_id) group by pd.status) x),
      'avg_match_score', (select round(avg(a.match_score), 1) from al a join per using (donation_id) where a.status in ('accepted','completed')),
      'match_scores', (select coalesce(jsonb_agg(round(a.match_score)), '[]') from al a join per using (donation_id) where a.match_score is not null)
    ),
    'activity', (
      select coalesce(jsonb_agg(e order by e->>'at' desc), '[]') from (
        (select jsonb_build_object('at', d.donation_date, 'type', 'donation', 'text', 'DON-' || d.donation_id, 'who', b.branch, 'status', d.status) e
         from dn d join br b using (branch_id) order by d.donation_date desc limit 8)
        union all
        (select jsonb_build_object('at', a.delivery_time, 'type', 'delivered', 'text', 'DON-' || a.donation_id, 'who', cp.name, 'status', 'delivered')
         from al a join charity_profile cp using (charity_id) where a.delivery_time is not null order by a.delivery_time desc limit 8)
        union all
        (select jsonb_build_object('at', w.waste_date::timestamptz + interval '12 hours', 'type', 'waste', 'text', w.category, 'who', b.branch, 'value', w.quantity)
         from w join br b using (branch_id) order by w.waste_date desc limit 8)
        union all
        (select jsonb_build_object('at', u.created_at, 'type', 'user', 'text', u.first_name || ' ' || u.last_name, 'who', r.name)
         from app_user u join role r using (role_id) order by u.created_at desc limit 8)
      ) s
    ),
    'health', jsonb_build_object(
      'db_time', now(),
      'last_waste', (select max(waste_date) from waste_record),
      'last_donation', (select max(donation_date) from donation),
      'last_stock', (select max(received_date) from inventory),
      'forecast_last_refresh', (select max(created_at) from demand_forecast where model_version = 'dt-v1'),
      'cron', (select jsonb_build_object('status', d.status, 'end_time', d.end_time)
               from cron.job_run_details d join cron.job j using (jobid)
               where j.jobname = 'waste2worth-refresh-forecasts' order by d.end_time desc nulls last limit 1),
      'tables', jsonb_build_object('inventory', (select count(*) from inventory), 'waste_record', (select count(*) from waste_record),
                                   'donation', (select count(*) from donation), 'recipe', (select count(*) from recipe), 'app_user', (select count(*) from app_user))
    ),
    'options', jsonb_build_object(
      'cities', (select coalesce(jsonb_agg(distinct city order by city), '[]') from branch where city is not null),
      'orgs', (select coalesce(jsonb_agg(jsonb_build_object('id', org_id, 'name', name) order by name), '[]') from organization)
    )
  ) into v;
  return v;
end $$;

revoke all on function public.admin_dashboard(date, date, text, bigint) from public, anon;
grant execute on function public.admin_dashboard(date, date, text, bigint) to authenticated;
