-- =====================================================================
-- 21b_remove_demo_data.sql : delete everything 21_demo_data.sql added
-- (the 5 demo accounts, their organizations, branches, stock, waste,
-- donations, deliveries, charities and notifications). Real accounts
-- and their data are not touched.
-- =====================================================================
select public.remove_demo_data();
select count(*) as demo_accounts_left from auth.users where email like 'waste2worth.team1+%@gmail.com';
