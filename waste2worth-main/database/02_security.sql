set client_min_messages = warning;
-- =====================================================================
-- 02_security.sql : roles seed, sign-up trigger, Row Level Security (NFR 2)
-- =====================================================================

insert into role (name, description, access_level) values
  ('admin',         'System administrator – full access, external dashboard', 5),
  ('food_provider', 'Restaurant / hotel / supermarket manager',                3),
  ('staff',         'Branch staff – records inventory and waste',              2),
  ('charity',       'Charitable organization receiving food',                  2),
  ('driver',        'Delivery driver',                                         1)
on conflict (name) do nothing;

-- ---------------------------------------------------------------------
-- Helper: role name of the logged-in user
-- ---------------------------------------------------------------------
create or replace function public.current_role_name()
returns text language sql stable security definer set search_path = public as $$
  select r.name from app_user u join role r using (role_id) where u.user_id = auth.uid();
$$;

create or replace function public.is_admin()
returns boolean language sql stable as $$ select coalesce(public.current_role_name() = 'admin', false) $$;

create or replace function public.is_provider()
returns boolean language sql stable as $$ select coalesce(public.current_role_name() in ('admin','food_provider','staff'), false) $$;

-- ---------------------------------------------------------------------
-- Create app_user row automatically when someone signs up from the app.
-- The app sends first_name, last_name, role in the sign-up metadata.
-- Nobody can sign themselves up as admin.
-- ---------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_role text := coalesce(new.raw_user_meta_data->>'role', 'food_provider');
begin
  if v_role not in ('food_provider','staff','charity','driver') then
    v_role := 'food_provider';
  end if;
  insert into app_user (user_id, first_name, last_name, email, role_id, account_status)
  values (new.id,
          coalesce(nullif(new.raw_user_meta_data->>'first_name',''), split_part(new.email,'@',1)),
          coalesce(nullif(new.raw_user_meta_data->>'last_name',''), '-'),
          new.email,
          (select role_id from role where name = v_role),
          case when v_role = 'charity' then 'pending' else 'active' end);
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------
-- Enable RLS on every table
-- ---------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array['role','app_user','user_phone_number','organization','branch','branch_phone_number',
    'staff','charity_profile','food_category','food_item','inventory','price_discount','composting',
    'waste_record','waste_analysis','analyzed_in','carbon_report','demand_forecast','donation',
    'donation_item','donation_allocation','delivery','delivery_driver_phone_number','food_safety_check','notification']
  loop
    execute format('alter table %I enable row level security', t);
    -- admin can do everything
    execute format('drop policy if exists admin_all on %I', t);
    execute format('create policy admin_all on %I for all to authenticated using (public.is_admin()) with check (public.is_admin())', t);
    -- every logged-in user can read (demo / pilot scope)
    execute format('drop policy if exists read_all on %I', t);
    execute format('create policy read_all on %I for select to authenticated using (true)', t);
  end loop;
end $$;

-- Notifications: only the owner reads them (replace the generic read policy)
drop policy if exists read_all on notification;
create policy own_notifications on notification for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
create policy mark_read on notification for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Users can update their own profile & phone numbers (not their role)
create policy own_profile on app_user for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid() and role_id = (select role_id from app_user where user_id = auth.uid()));
create policy own_phone on user_phone_number for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Food providers & staff manage the provider side
do $$
declare t text;
begin
  foreach t in array array['organization','branch','branch_phone_number','staff','food_item','inventory',
    'price_discount','composting','waste_record','waste_analysis','analyzed_in','carbon_report',
    'demand_forecast','donation','donation_item']
  loop
    execute format('drop policy if exists provider_write on %I', t);
    execute format('create policy provider_write on %I for all to authenticated using (public.is_provider()) with check (public.is_provider())', t);
  end loop;
end $$;

-- Charities manage their own profile and answer allocations
create policy charity_own_profile on charity_profile for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy charity_answer_allocation on donation_allocation for update to authenticated
  using (charity_id in (select charity_id from charity_profile where user_id = auth.uid()));
create policy provider_allocation on donation_allocation for insert to authenticated
  with check (public.is_provider());

-- Drivers update their deliveries and record safety checks
create policy provider_delivery on delivery for insert to authenticated with check (public.is_provider());
create policy driver_delivery on delivery for update to authenticated
  using (driver_id = auth.uid() or public.is_provider());
create policy driver_phone on delivery_driver_phone_number for all to authenticated
  using (public.is_provider() or delivery_id in (select delivery_id from delivery where driver_id = auth.uid()))
  with check (public.is_provider() or delivery_id in (select delivery_id from delivery where driver_id = auth.uid()));
create policy safety_check_insert on food_safety_check for insert to authenticated
  with check (checked_by = auth.uid());
