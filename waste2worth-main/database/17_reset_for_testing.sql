-- =====================================================================
-- 17_reset_for_testing.sql – empty the system before real team testing
-- (12 Dec 2026, asked by the team)
--
-- 1. Copies every table of the public schema into schema backup_20261212
--    (so nothing is lost: the old demo data can be looked at or restored).
-- 2. Deletes all operational data, all charities and every account
--    except the admin, and restarts the id counters (first donation = DON-1).
--
-- Kept: role, food_category, food_item, recipe, city_location, the ML
-- functions, and the admin account (app_user + auth user + its phone).
-- =====================================================================

-- 1. backup ------------------------------------------------------------
create schema if not exists backup_20261212;
revoke all on schema backup_20261212 from anon, authenticated;

do $$
declare r record;
begin
  for r in select tablename from pg_tables where schemaname = 'public' loop
    execute format('drop table if exists backup_20261212.%I', r.tablename);
    execute format('create table backup_20261212.%I as table public.%I', r.tablename, r.tablename);
  end loop;
  execute 'drop table if exists backup_20261212.auth_users';
  execute 'create table backup_20261212.auth_users as select id, email, created_at, raw_user_meta_data from auth.users';
end $$;

-- 2. wipe --------------------------------------------------------------
-- every public table except the reference data and the user table itself
do $$
declare
  keep text[] := array['role', 'food_category', 'food_item', 'recipe', 'city_location', 'app_user', 'user_phone_number'];
  list text;
begin
  select string_agg(format('public.%I', tablename), ', ')
    into list
    from pg_tables
   where schemaname = 'public' and tablename <> all (keep);
  execute 'truncate ' || list || ' restart identity cascade';
end $$;

-- accounts: everyone except the admin(s)
delete from auth.users u
 where not exists (
   select 1 from public.app_user a join public.role r on r.role_id = a.role_id
    where a.user_id = u.id and r.name = 'admin');
-- app_user rows without an auth user (old seed rows)
delete from public.app_user a
 where not exists (select 1 from auth.users u where u.id = a.user_id);

-- check: what is left
select 'auth users' as what, count(*) from auth.users
union all select 'app users', count(*) from public.app_user
union all select 'organizations', count(*) from public.organization
union all select 'charities', count(*) from public.charity_profile
union all select 'inventory', count(*) from public.inventory
union all select 'donations', count(*) from public.donation
union all select 'food items (kept)', count(*) from public.food_item
union all select 'recipes (kept)', count(*) from public.recipe;
