-- =====================================================================
-- 09_pickup_safety.sql : the database itself blocks pickup until a
-- food-safety check has passed (FR 6). Before this, only the app hid
-- the button; found during testing (TC-FR6-04).
-- =====================================================================
create or replace function public.require_safety_check()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'picked_up' and not exists (
       select 1 from food_safety_check c
       where c.delivery_id = new.delivery_id and c.compliance_status = 'passed') then
    raise exception 'Pickup needs a passed food safety check first';
  end if;
  return new;
end $$;

drop trigger if exists trg_require_safety_check on delivery;
create trigger trg_require_safety_check before update of status on delivery
  for each row when (old.status is distinct from new.status) execute function public.require_safety_check();
