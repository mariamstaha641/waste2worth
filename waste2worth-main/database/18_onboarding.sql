-- =====================================================================
-- 18_onboarding.sql – first steps of real users (team testing)
--  * setup_organization(): a new food provider creates its organization
--    and first branch in one step (owner = the signed-in user).
--  * staff.email: a manager adds a staff member by email; the staff
--    account is linked to that branch automatically, whether it signs
--    up before or after being added.
-- =====================================================================

alter table staff add column if not exists email text;

-- 1. organization + first branch --------------------------------------
create or replace function public.setup_organization(
  p_org_name text, p_type text, p_branch_name text, p_city text,
  p_street text default null, p_phone text default null)
returns bigint language plpgsql security definer set search_path = public as $$
declare
  v_org bigint;
  v_branch bigint;
begin
  if auth.uid() is null or public.current_role_name() not in ('admin', 'food_provider') then
    raise exception 'Only food provider accounts can create an organization';
  end if;
  if coalesce(trim(p_org_name), '') = '' then raise exception 'Organization name is required'; end if;
  if p_type not in ('restaurant','hotel','supermarket','cafeteria','cloud_kitchen','household','other') then
    raise exception 'Unknown organization type';
  end if;

  insert into organization (name, type, street, city, governorate, owner_id)
  values (trim(p_org_name), p_type, nullif(trim(p_street), ''), p_city, p_city, auth.uid())
  returning org_id into v_org;

  -- latitude / longitude are filled from city_location by the branch trigger (12_city_location.sql)
  insert into branch (name, street, city, governorate, org_id)
  values (coalesce(nullif(trim(p_branch_name), ''), trim(p_org_name)), nullif(trim(p_street), ''), p_city, p_city, v_org)
  returning branch_id into v_branch;

  if coalesce(trim(p_phone), '') ~ '^\+?[0-9]{8,15}$' then
    insert into branch_phone_number (branch_id, phone_number) values (v_branch, trim(p_phone));
  end if;
  return v_branch;
end $$;
grant execute on function public.setup_organization(text, text, text, text, text, text) to authenticated;

-- 2. staff linked by email ---------------------------------------------
create or replace function public.link_staff_account()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.email is not null and new.user_id is null then
    select a.user_id into new.user_id
      from app_user a join role r on r.role_id = a.role_id
     where lower(a.email) = lower(trim(new.email)) and r.name = 'staff'
       and not exists (select 1 from staff s where s.user_id = a.user_id)
     limit 1;
  end if;
  return new;
end $$;
drop trigger if exists trg_link_staff_account on staff;
create trigger trg_link_staff_account before insert or update of email on staff
  for each row execute function public.link_staff_account();

-- sign-up trigger (same as 16_auth_email.sql) + link a new staff account to the staff row with its email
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

  if v_role = 'staff' then
    -- user_id is unique in staff, so only the first matching row is linked
    update staff set user_id = new.id
     where staff_id = (select staff_id from staff
                        where lower(email) = lower(new.email) and user_id is null
                        order by staff_id limit 1);
  end if;

  return new;
end $$;
