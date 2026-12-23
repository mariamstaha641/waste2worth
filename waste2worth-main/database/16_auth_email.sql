-- =====================================================================
-- 16_auth_email.sql – sign-up works with email confirmation turned on
-- With "Confirm email" on, sign-up returns no session, so the app cannot
-- insert the phone number or the charity profile itself (RLS). The
-- auth trigger now creates them from the sign-up metadata:
--   first_name, last_name, role, phone, org_name, city
-- Nobody can sign themselves up as admin.
-- =====================================================================
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  m jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_role text := coalesce(m->>'role', 'food_provider');
  v_first text := coalesce(nullif(trim(m->>'first_name'), ''), split_part(new.email, '@', 1));
  v_last text := coalesce(nullif(trim(m->>'last_name'), ''), '-');
  v_phone text := nullif(trim(m->>'phone'), '');
  v_city text := coalesce(nullif(trim(m->>'city'), ''), 'Alexandria');
begin
  if v_role not in ('food_provider', 'staff', 'charity', 'driver') then
    v_role := 'food_provider';
  end if;

  insert into app_user (user_id, first_name, last_name, email, role_id, account_status)
  values (new.id, v_first, v_last, new.email,
          (select role_id from role where name = v_role),
          case when v_role = 'charity' then 'pending' else 'active' end)
  on conflict (user_id) do nothing;

  if v_phone is not null and v_phone ~ '^\+?[0-9]{8,15}$' then
    insert into user_phone_number (user_id, phone_number) values (new.id, v_phone)
    on conflict do nothing;
  end if;

  if v_role = 'charity' then
    insert into charity_profile (name, contact_email, city, governorate, user_id)
    values (coalesce(nullif(trim(m->>'org_name'), ''), v_first || ' ' || v_last), new.email, v_city, v_city, new.id);
  end if;

  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users for each row execute function public.handle_new_user();
