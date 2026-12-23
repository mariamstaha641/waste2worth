-- =====================================================================
-- 11_stock_and_charity_rules.sql : fixes for defects found in team testing
--   D4  stock was not reduced after a donation was picked up / delivered
--   D5  a batch could be promised in several donations (more than in stock)
--   D6  matching listed charities that have no app account to answer
--   D7  a charity whose account was still pending could accept an offer
-- =====================================================================

-- D4: reduce stock at pickup (keeps the original status sync)
create or replace function public.sync_delivery_status()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_donation bigint;
begin
  select donation_id into v_donation from donation_allocation where allocation_id = new.allocation_id;
  -- food leaves the stock once, when the driver takes it
  if old.status = 'scheduled' and new.status in ('picked_up','in_transit','delivered') then
    update inventory i set quantity = greatest(0, i.quantity - di.quantity)
    from donation_item di
    where di.donation_id = v_donation and di.inventory_id = i.inventory_id;
  end if;
  if new.status = 'picked_up' then
    update donation set status = 'picked_up' where donation_id = v_donation;
    new.pickup_time := coalesce(new.pickup_time, now());
  elsif new.status = 'delivered' then
    update donation set status = 'delivered' where donation_id = v_donation;
    update donation_allocation set status = 'completed' where allocation_id = new.allocation_id;
    new.delivery_time := coalesce(new.delivery_time, now());
  end if;
  return new;
end $$;

-- D5: a donation cannot promise more than is left in the batch
create or replace function public.check_donation_item_stock()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_stock numeric; v_promised numeric;
begin
  select quantity into v_stock from inventory where inventory_id = new.inventory_id;
  select coalesce(sum(di.quantity), 0) into v_promised
  from donation_item di join donation d using (donation_id)
  where di.inventory_id = new.inventory_id
    and d.status in ('available','matched')
    and di.item_id is distinct from new.item_id;
  if new.quantity > v_stock - v_promised then
    raise exception 'Only % left in this batch (% in stock, % already promised in other donations)',
      greatest(v_stock - v_promised, 0), v_stock, v_promised;
  end if;
  return new;
end $$;
drop trigger if exists trg_donation_item_stock on donation_item;
create trigger trg_donation_item_stock before insert or update of quantity on donation_item
  for each row execute function public.check_donation_item_stock();

-- D6: only charities with an account are matched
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
      and cp.user_id is not null   -- only charities with an app account can answer the offer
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

-- D7: the charity's account status follows the admin's verification
create or replace function public.sync_charity_account()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.user_id is not null then
    update app_user set account_status = case new.verification_status
        when 'verified' then 'active' when 'rejected' then 'suspended' else 'pending' end
    where user_id = new.user_id;
  end if;
  return new;
end $$;
drop trigger if exists trg_sync_charity_account on charity_profile;
create trigger trg_sync_charity_account after insert or update of verification_status, user_id on charity_profile
  for each row execute function public.sync_charity_account();

-- ...and only a verified charity with an active account can answer an offer
drop policy if exists charity_answer_allocation on donation_allocation;
create policy charity_answer_allocation on donation_allocation for update to authenticated
  using (charity_id in (
    select cp.charity_id from charity_profile cp join app_user u on u.user_id = cp.user_id
    where cp.user_id = auth.uid() and cp.verification_status = 'verified' and u.account_status = 'active'));

-- one-time corrections of existing data
update app_user u set account_status = case cp.verification_status
    when 'verified' then 'active' when 'rejected' then 'suspended' else 'pending' end
from charity_profile cp where cp.user_id = u.user_id;

update inventory i set quantity = greatest(0, i.quantity - x.q)
from (select di.inventory_id, sum(di.quantity) q
      from donation_item di join donation d using (donation_id)
      where d.status in ('picked_up','delivered') and d.donation_date >= '2026-12-12'
      group by di.inventory_id) x
where x.inventory_id = i.inventory_id;
