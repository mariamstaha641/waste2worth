-- =====================================================================
-- 05_app_support.sql : extra rules needed by the mobile app workflows
-- =====================================================================

-- Drivers can claim an unassigned delivery
drop policy if exists driver_claim on delivery;
create policy driver_claim on delivery for update to authenticated
  using (driver_id is null and public.current_role_name() = 'driver')
  with check (driver_id = auth.uid());

-- Keep donation / allocation status in sync with the delivery status
create or replace function public.sync_delivery_status()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_donation bigint;
begin
  select donation_id into v_donation from donation_allocation where allocation_id = new.allocation_id;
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
drop trigger if exists trg_delivery_status on delivery;
create trigger trg_delivery_status before update of status on delivery
  for each row when (old.status is distinct from new.status) execute function public.sync_delivery_status();

-- When a provider allocates a donation: mark it matched and notify the charity
create or replace function public.on_allocation_created()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_user uuid;
begin
  update donation set status = 'matched' where donation_id = new.donation_id and status = 'available';
  select user_id into v_user from charity_profile where charity_id = new.charity_id;
  if v_user is not null then
    insert into notification (user_id, type, title, body)
    values (v_user, 'donation', 'New food donation offered',
            new.quantity || ' kg of surplus food is waiting for your confirmation.');
  end if;
  return new;
end $$;
drop trigger if exists trg_allocation_created on donation_allocation;
create trigger trg_allocation_created after insert on donation_allocation
  for each row execute function public.on_allocation_created();

-- When a charity accepts: create the delivery job automatically
create or replace function public.on_allocation_accepted()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'accepted' and old.status = 'proposed' then
    insert into delivery (status, fee, allocation_id) values ('scheduled', 0, new.allocation_id)
    on conflict (allocation_id) do nothing;
  elsif new.status = 'rejected' and old.status = 'proposed' then
    update donation set status = 'available' where donation_id = new.donation_id;
  end if;
  return new;
end $$;
drop trigger if exists trg_allocation_accepted on donation_allocation;
create trigger trg_allocation_accepted after update of status on donation_allocation
  for each row execute function public.on_allocation_accepted();

-- Waste spike alert (FR 3): after each waste record, notify providers/admins if the branch's day total is a spike
create or replace function public.on_waste_recorded()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_branch bigint; v_today numeric; v_mu numeric; v_sd numeric;
begin
  select branch_id into v_branch from inventory where inventory_id = new.inventory_id;
  select coalesce(sum(w.quantity),0) into v_today from waste_record w join inventory i using (inventory_id)
   where i.branch_id = v_branch and w.waste_date = new.waste_date;
  select avg(t), coalesce(stddev_samp(t),0) into v_mu, v_sd from (
    select sum(w.quantity) t from waste_record w join inventory i using (inventory_id)
    where i.branch_id = v_branch and w.waste_date between new.waste_date - 30 and new.waste_date - 1
    group by w.waste_date) x;
  if v_mu is not null and v_today > v_mu + 2 * v_sd then
    insert into notification (user_id, branch_id, type, title, body)
    select u.user_id, v_branch, 'waste_spike', 'Unusual waste spike detected',
           'Waste today is ' || round(v_today,1) || ' kg (normal ≈ ' || round(v_mu,1) || ' kg). Check storage and preparation.'
    from app_user u join role r using (role_id) where r.name in ('admin','food_provider');
  end if;
  return new;
end $$;
drop trigger if exists trg_waste_recorded on waste_record;
create trigger trg_waste_recorded after insert on waste_record
  for each row execute function public.on_waste_recorded();

-- Charity sign-up from the app creates its profile
drop policy if exists charity_insert_profile on charity_profile;
create policy charity_insert_profile on charity_profile for insert to authenticated
  with check (user_id = auth.uid());
