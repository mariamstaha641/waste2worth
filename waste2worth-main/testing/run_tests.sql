-- =====================================================================
-- run_tests.sql : automated test cases for Waste2Worth (FR 1–7, NFR 1–3,
-- sign-up, onboarding, chef, forecast)            version 2 – 12 Dec 2026
--
-- Run the whole file in the Supabase SQL editor.
-- The suite creates its OWN test data (test accounts through the real
-- sign-up trigger, an organization, a branch, a charity, a driver, stock
-- and waste history), runs every case, and then rolls EVERYTHING back.
-- Nothing is left in the database and the team's real accounts are not
-- touched. The last statement prints one row per case with PASS / FAIL.
-- =====================================================================
create temp table if not exists tc (id text, req text, title text, expected text, actual text, ms numeric, pass boolean);
truncate tc;

-- results are kept in a variable, because the final rollback also undoes table inserts
create or replace function pg_temp.tc_row(p_id text, p_req text, p_title text, p_expected text, p_actual text, p_ms numeric, p_pass boolean)
returns jsonb language sql immutable as $f$
  select jsonb_build_array(jsonb_build_object('id', p_id, 'req', p_req, 'title', p_title, 'expected', p_expected,
                                              'actual', p_actual, 'ms', p_ms, 'pass', coalesce(p_pass, false)))
$f$;

do $$
declare
  res jsonb := '[]';
  b_id bigint; f_ready bigint; f_milk bigint; inv bigint; inv2 bigint; inv_h bigint; don bigint; alloc bigint; del bigint;
  ch_id bigint; ch_uid uuid; ch2_uid uuid; drv_uid uuid; prov_uid uuid; staff_uid uuid; staff2_uid uuid; admin_uid uuid;
  rec record; n int; n2 int; txt text; ok boolean; t0 timestamptz; ms numeric; j jsonb;
  zero uuid := '00000000-0000-0000-0000-000000000000';
begin
  begin  -- ============ everything inside this block is rolled back at the end
  select food_item_id into f_ready from food_item where name = 'Koshari meal';
  select food_item_id into f_milk  from food_item where name = 'Fresh milk';
  select u.user_id into admin_uid from app_user u join role r using (role_id) where r.name = 'admin' limit 1;

  ------------------------------------------------------------------ Sign-up (FR 1 accounts) through the real auth trigger
  prov_uid := gen_random_uuid(); ch_uid := gen_random_uuid(); ch2_uid := gen_random_uuid();
  drv_uid := gen_random_uuid(); staff_uid := gen_random_uuid(); staff2_uid := gen_random_uuid();
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, email_confirmed_at) values
    (prov_uid, zero, 'authenticated', 'authenticated', 'tc.provider@test.w2w', '{"first_name":"Test","last_name":"Provider","role":"food_provider","phone":"01000000001"}', now()),
    (ch_uid,   zero, 'authenticated', 'authenticated', 'tc.charity@test.w2w',  '{"first_name":"Test","last_name":"Charity","role":"charity","org_name":"TC Food Bank","city":"Alexandria","phone":"01000000002"}', now()),
    (ch2_uid,  zero, 'authenticated', 'authenticated', 'tc.charity2@test.w2w', '{"first_name":"Pending","last_name":"Charity","role":"charity","org_name":"TC Pending Charity","city":"Alexandria"}', now()),
    (drv_uid,  zero, 'authenticated', 'authenticated', 'tc.driver@test.w2w',   '{"first_name":"Test","last_name":"Driver","role":"driver"}', now()),
    (staff_uid,zero, 'authenticated', 'authenticated', 'tc.staff@test.w2w',    '{"first_name":"Test","last_name":"Staff","role":"staff"}', now());

  select count(*) filter (where a.user_id = prov_uid and r.name = 'food_provider'),
         count(*) filter (where a.user_id = ch_uid and r.name = 'charity' and a.account_status = 'pending')
    into n, n2 from app_user a join role r using (role_id) where a.user_id in (prov_uid, ch_uid);
  select count(*) into inv from user_phone_number where user_id in (prov_uid, ch_uid);
  select cp.charity_id, cp.name into ch_id, txt from charity_profile cp where cp.user_id = ch_uid;
  res := res || pg_temp.tc_row('TC-AUTH-01', 'FR 1', 'Sign-up creates the profile, phone number and charity profile (email confirmation on)',
    'provider + pending charity + 2 phones + charity "TC Food Bank"',
    n || ' provider, ' || n2 || ' pending charity, ' || inv || ' phones, charity "' || coalesce(txt, '-') || '"', null,
    n = 1 and n2 = 1 and inv = 2 and txt = 'TC Food Bank');

  begin
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data) values
      (gen_random_uuid(), zero, 'authenticated', 'authenticated', 'tc.hacker@test.w2w', '{"role":"admin"}');
    select r.name into txt from app_user a join role r using (role_id) where a.email = 'tc.hacker@test.w2w';
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then txt := 'error: ' || sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-AUTH-02', 'NFR 2', 'Someone signs up asking for the admin role', 'gets food_provider, not admin',
      coalesce(txt, '-'), null, txt = 'food_provider');
  end;

  ------------------------------------------------------------------ Onboarding
  perform set_config('request.jwt.claims', json_build_object('sub', prov_uid, 'role', 'authenticated')::text, true);
  b_id := setup_organization('TC Kitchen', 'restaurant', 'TC Smouha', 'Alexandria', 'Test street', '0341234567');
  perform set_config('request.jwt.claims', '', true);
  select b.latitude is not null and o.owner_id = prov_uid, (select count(*) from branch_phone_number p where p.branch_id = b.branch_id)
    into ok, n from branch b join organization o using (org_id) where b.branch_id = b_id;
  res := res || pg_temp.tc_row('TC-ONB-01', 'FR 1', 'A new food provider creates its organization and first branch',
    'owner = provider, location from city, 1 phone', 'owner + location ' || coalesce(ok::text, 'false') || ', ' || n || ' phone', null, ok and n = 1);

  begin
    perform set_config('request.jwt.claims', json_build_object('sub', drv_uid, 'role', 'authenticated')::text, true);
    begin
      perform setup_organization('TC Driver Org', 'restaurant', 'X', 'Alexandria');
      txt := 'accepted';
    exception when others then txt := 'rejected';
    end;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then txt := 'error: ' || sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-ONB-02', 'NFR 2', 'A driver account tries to create an organization', 'rejected', txt, null, txt = 'rejected');
  end;

  insert into staff (full_name, job_title, branch_id, email) values ('Test Staff', 'Cashier', b_id, 'TC.Staff@test.w2w');
  insert into staff (full_name, job_title, branch_id, email) values ('Later Staff', 'Cook', b_id, 'tc.staff2@test.w2w');
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data) values
    (staff2_uid, zero, 'authenticated', 'authenticated', 'tc.staff2@test.w2w', '{"first_name":"Later","last_name":"Staff","role":"staff"}');
  select count(*) into n from staff where branch_id = b_id and user_id in (staff_uid, staff2_uid);
  res := res || pg_temp.tc_row('TC-ONB-03', 'FR 1', 'Staff added by email are linked to their account (signed up before and after)',
    '2 linked', n || ' linked', null, n = 2);

  ------------------------------------------------------------------ Forecast for a brand-new branch (no stock yet)
  j := forecast_week(b_id);
  res := res || pg_temp.tc_row('TC-FR2-04', 'FR 2', 'A new branch with no stock gets no made-up forecast', 'ready = false, 0 days',
    'ready = ' || (j->>'ready') || ', ' || jsonb_array_length(j->'days') || ' days', null,
    (j->>'ready')::boolean = false and jsonb_array_length(j->'days') = 0);

  ------------------------------------------------------------------ test fixtures: verified charity, stock + waste history
  update charity_profile set verification_status = 'verified', beneficiary_capacity = 100,
         needed_categories = array['Prepared Food', 'Dairy'] where charity_id = ch_id;
  insert into inventory (batch_number, quantity, unit, expiry_date, received_date, food_item_id, branch_id)
    values ('TC-H', 300, 'meal', current_date + 5, current_date - 12, f_ready, b_id) returning inventory_id into inv_h;
  insert into waste_record (waste_date, quantity, waste_reason, inventory_id)
    select current_date - d, 4 + (d % 3), 'expired', inv_h from generate_series(2, 11) d;

  ------------------------------------------------------------------ FR 1
  begin
    begin
      insert into inventory (batch_number, quantity, unit, expiry_date, received_date, food_item_id, branch_id)
      values ('TC-1', 5, 'kg', current_date - 1, current_date, f_milk, b_id);
      txt := 'accepted';
    exception when check_violation then txt := 'rejected (check constraint)';
    end;
    res := res || pg_temp.tc_row('TC-FR1-01','FR 1','Stock whose expiry date is before its received date','rejected', txt, null, txt like 'rejected%');
  end;

  begin
    insert into inventory (batch_number, quantity, unit, expiry_date, received_date, food_item_id, branch_id)
    values ('TC-1a', 5, 'l', current_date + 1, current_date, f_milk, b_id) returning inventory_id into inv;
    insert into inventory (batch_number, quantity, unit, expiry_date, received_date, food_item_id, branch_id)
    values ('TC-1b', 5, 'l', current_date - 1, current_date - 6, f_milk, b_id) returning inventory_id into inv2;
    select string_agg(expiry_alert, ' / ' order by inventory_id) into txt from v_inventory_status where inventory_id in (inv, inv2);
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then txt := 'error: ' || sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-FR1-02','FR 1','Expiry alert for stock expiring tomorrow / expired yesterday','critical / expired', txt, null, txt = 'critical / expired');
  end;

  begin
    insert into inventory (batch_number, quantity, unit, expiry_date, received_date, food_item_id, branch_id)
    values ('TC-H', 5, 'kg', current_date + 3, current_date, f_milk, b_id);
    txt := 'accepted';
  exception when unique_violation then txt := 'rejected (duplicate batch)';
  end;
  res := res || pg_temp.tc_row('TC-FR1-03','FR 1','The same batch number twice in one branch','rejected', txt, null, txt like 'rejected%');

  ------------------------------------------------------------------ FR 2
  select level, round(p_low + p_medium + p_high, 6) as s into rec
    from ml_waste_level('Restaurant','Prepared Food',150,60,90,2,5,100,'No','Hot',12,5);
  res := res || pg_temp.tc_row('TC-FR2-01','FR 2','Waste-risk model returns a class with probabilities that sum to 1',
    'Low/Medium/High, sum = 1', coalesce(rec.level,'null') || ', sum = ' || rec.s, null, rec.level in ('Low','Medium','High') and rec.s = 1);

  begin
    t0 := clock_timestamp();
    perform refresh_forecasts(7);
    ms := extract(epoch from clock_timestamp() - t0) * 1000;
    select count(*), count(*) filter (where model_version = 'dt-v1') into n, n2 from demand_forecast where branch_id = b_id;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then n := -1; end if;
    res := res || pg_temp.tc_row('TC-FR2-02','FR 2','Nightly 7-day demand forecast is written by the deployed model',
      'rows > 0, all dt-v1', n || ' rows for the test branch, ' || n2 || ' dt-v1', round(ms), n > 0 and n = n2);
  end;

  select count(*), count(*) filter (where ai_waste_risk is null) into n, n2 from v_inventory_ai where quantity > 0 and branch_id = b_id;
  res := res || pg_temp.tc_row('TC-FR2-03','FR 2','Every stock batch gets an AI waste-risk level','0 batches without a level',
    n2 || ' of ' || n || ' without a level', null, n > 0 and n2 = 0);

  j := forecast_week(b_id);
  select count(*) into n from jsonb_array_elements(j->'days'->0->'categories') c where c->>'category' <> 'Prepared Food';
  res := res || pg_temp.tc_row('TC-FR2-05','FR 2','After stock is added the forecast covers only the kinds of food the branch stocks',
    'ready, 7 days, only Prepared Food', 'ready = ' || (j->>'ready') || ', ' || jsonb_array_length(j->'days') || ' days, ' || n || ' other categories', null,
    (j->>'ready')::boolean and jsonb_array_length(j->'days') = 7 and n = 0);

  ------------------------------------------------------------------ FR 3
  txt := null;
  begin
    insert into inventory (batch_number, quantity, unit, expiry_date, received_date, food_item_id, branch_id)
    values ('TC-3', 500, 'kg', current_date + 3, current_date, f_ready, b_id) returning inventory_id into inv;
    insert into waste_record (quantity, waste_reason, inventory_id) values (400, 'overproduction', inv);
    select count(*) into n from detect_waste_spikes() where branch_id = b_id and waste_date = current_date;
    select count(*) into n2 from notification where type = 'waste_spike' and branch_id = b_id and created_at >= now() - interval '1 minute';
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then n := -1; txt := sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-FR3-01','FR 3','A sudden 400 kg waste record (usual: 4–6 kg a day) is flagged as a spike and notified',
      'spike detected + notification', 'spike rows: ' || n || ', notifications: ' || coalesce(n2,0) || coalesce(' / ' || txt, ''), null, n > 0 and n2 > 0);
  end;

  ------------------------------------------------------------------ FR 4
  begin
    insert into inventory (batch_number, quantity, unit, unit_price, expiry_date, received_date, food_item_id, branch_id)
    values ('TC-4', 10, 'meal', 100, current_date + 1, current_date, f_ready, b_id) returning inventory_id into inv;
    perform suggest_discounts();
    select percentage, status into rec from price_discount where inventory_id = inv order by discount_id desc limit 1;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then rec := null; end if;
    res := res || pg_temp.tc_row('TC-FR4-01','FR 4','Stock expiring tomorrow gets a suggested discount','50%, suggested',
      coalesce(round(rec.percentage) || '%, ' || rec.status, 'none'), null, rec.percentage = 50 and rec.status = 'suggested');
  end;

  ------------------------------------------------------------------ FR 5
  insert into inventory (batch_number, quantity, unit, expiry_date, received_date, food_item_id, branch_id)
    values ('TC-5', 20, 'meal', current_date + 2, current_date, f_ready, b_id) returning inventory_id into inv;
  insert into donation (pickup_deadline, branch_id) values (now() + interval '6 hours', b_id) returning donation_id into don;
  insert into donation_item (quantity, unit, donation_id, inventory_id) values (20, 'meal', don, inv);
  t0 := clock_timestamp();
  select count(*), bool_and(cp.verification_status = 'verified' and m.score between 0 and 100)
    into n, ok from match_charities(don) m join charity_profile cp on cp.charity_id = m.charity_id;
  ms := extract(epoch from clock_timestamp() - t0) * 1000;
  res := res || pg_temp.tc_row('TC-FR5-01','FR 5','Charity matching returns only verified charities with a 0–100 score',
    'only verified, scores 0–100', n || ' charities, only verified = ' || coalesce(ok::text,'?'), round(ms), n > 0 and ok);

  select count(*) into n from charity_profile where verification_status <> 'verified';
  select count(*) into n2 from match_charities(don) m
    join charity_profile cp on cp.charity_id = m.charity_id where cp.verification_status <> 'verified';
  res := res || pg_temp.tc_row('TC-FR5-02','FR 5','Unverified (pending) charities never appear in the matches','0 unverified in results',
    n2 || ' unverified in results (' || n || ' unverified exist)', null, n2 = 0 and n > 0);

  insert into charity_profile (name, contact_email, verification_status, city, governorate, needed_categories)
    values ('TC Charity Without App', 'nobody@test.w2w', 'verified', 'Alexandria', 'Alexandria', array['Prepared Food']);
  select count(*) into n from match_charities(don) m join charity_profile cp on cp.charity_id = m.charity_id where cp.user_id is null;
  res := res || pg_temp.tc_row('TC-FR5-03','FR 5','Charities without an app account are not offered donations','0 in results',
    n || ' without an account in results', null, n = 0);

  ------------------------------------------------------------------ FR 6
  txt := null; n := null; n2 := 0;
  begin
    insert into inventory (batch_number, quantity, unit, expiry_date, received_date, food_item_id, branch_id)
    values ('TC-6', 10, 'meal', current_date - 1, current_date - 3, f_ready, b_id) returning inventory_id into inv;
    insert into donation (pickup_deadline, branch_id) values (now() + interval '6 hours', b_id) returning donation_id into don;
    begin
      insert into donation_item (quantity, unit, donation_id, inventory_id) values (10, 'meal', don, inv);
      txt := 'accepted';
    exception when others then txt := 'rejected: ' || sqlerrm;
    end;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then txt := 'error: ' || sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-FR6-01','FR 6','Donating food that has already expired','rejected by the database', txt, null, txt like 'rejected%');
  end;

  begin
    insert into inventory (batch_number, quantity, unit, expiry_date, received_date, food_item_id, branch_id)
    values ('TC-6b', 10, 'meal', current_date + 2, current_date, f_ready, b_id) returning inventory_id into inv;
    insert into donation (pickup_deadline, branch_id) values (now() + interval '6 hours', b_id) returning donation_id into don;
    insert into donation_item (quantity, unit, donation_id, inventory_id) values (10, 'meal', don, inv);
    insert into donation_allocation (donation_id, charity_id, quantity, status) values (don, ch_id, 10, 'proposed') returning allocation_id into alloc;
    update donation_allocation set status = 'accepted' where allocation_id = alloc;
    select delivery_id, status into del, txt from delivery where allocation_id = alloc;
    n := 0;
    begin
      update delivery set status = 'picked_up', driver_id = drv_uid where delivery_id = del;
      n := 1;
    exception when others then n := 0;
    end;
    n2 := case when txt = 'scheduled' then 1 else 0 end;
    insert into food_safety_check (temperature_c, packaging_condition, food_condition, compliance_status, checked_by, delivery_id)
    values (4, 'good', 'fresh', 'passed', drv_uid, del);
    update delivery set status = 'picked_up', driver_id = drv_uid where delivery_id = del;
    update delivery set status = 'in_transit' where delivery_id = del;
    update delivery set status = 'delivered' where delivery_id = del;
    select d.status || ' / ' || a.status into txt from donation d join donation_allocation a using (donation_id) where a.allocation_id = alloc;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then txt := 'error: ' || sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-FR6-02','FR 6','Charity accepts an offer → a delivery job is created automatically','delivery scheduled',
      case n2 when 1 then 'delivery scheduled' else 'no delivery' end, null, n2 = 1);
    res := res || pg_temp.tc_row('TC-FR6-03','FR 6','Driver tries to pick up before a food-safety check','rejected',
      case n when 0 then 'rejected' else 'accepted' end, null, n = 0);
    res := res || pg_temp.tc_row('TC-FR6-04','FR 6','After a passed check the delivery goes picked up → in transit → delivered; donation and allocation follow',
      'delivered / completed', txt, null, txt = 'delivered / completed');
  end;

  txt := null; n := null;
  begin
    insert into inventory (batch_number, quantity, unit, expiry_date, received_date, food_item_id, branch_id)
    values ('TC-7', 8, 'kg', current_date + 3, current_date, f_milk, b_id) returning inventory_id into inv;
    update inventory set quantity = quantity - 1 where inventory_id = inv;
    insert into donation (pickup_deadline, branch_id) values (now() + interval '6 hours', b_id) returning donation_id into don;
    insert into donation_item (quantity, unit, donation_id, inventory_id) values (7, 'kg', don, inv);
    begin
      insert into donation (pickup_deadline, branch_id) values (now() + interval '6 hours', b_id) returning donation_id into n2;
      insert into donation_item (quantity, unit, donation_id, inventory_id) values (2, 'kg', n2, inv);
      n := 1;
    exception when others then n := 0;
    end;
    insert into donation_allocation (donation_id, charity_id, quantity, status) values (don, ch_id, 7, 'proposed') returning allocation_id into alloc;
    update donation_allocation set status = 'accepted' where allocation_id = alloc;
    select delivery_id into del from delivery where allocation_id = alloc;
    insert into food_safety_check (temperature_c, packaging_condition, food_condition, compliance_status, checked_by, delivery_id)
    values (4, 'good', 'fresh', 'passed', drv_uid, del);
    update delivery set status = 'picked_up', driver_id = drv_uid where delivery_id = del;
    update delivery set status = 'delivered' where delivery_id = del;
    select quantity::text into txt from inventory where inventory_id = inv;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then txt := 'error: ' || sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-FR6-05','FR 6','8 kg in stock, 1 kg wasted, 7 kg donated and delivered → stock left','0 kg', coalesce(txt,'?') || ' kg', null, txt ~ '^[0-9.]+$' and txt::numeric = 0);
    res := res || pg_temp.tc_row('TC-FR6-06','FR 6','The same batch is promised again in a second donation','rejected',
      case n when 0 then 'rejected' when 1 then 'accepted' else '?' end, null, n = 0);
  end;

  ------------------------------------------------------------------ FR 7 (platform reports through the admin dashboard)
  perform set_config('request.jwt.claims', json_build_object('sub', admin_uid, 'role', 'authenticated')::text, true);
  t0 := clock_timestamp();
  j := admin_dashboard();
  ms := extract(epoch from clock_timestamp() - t0) * 1000;
  perform set_config('request.jwt.claims', '', true);
  res := res || pg_temp.tc_row('TC-FR7-01','FR 7','Admin dashboard reports waste and CO₂e for the whole platform, never negative',
    'waste ≥ test waste (45 kg), CO₂e ≥ 0', 'waste ' || (j->'kpis'->>'waste_kg') || ' kg, CO₂e wasted ' || (j->'kpis'->>'co2_wasted_kg') || ' kg', round(ms),
    (j->'kpis'->>'waste_kg')::numeric >= 45 and (j->'kpis'->>'co2_wasted_kg')::numeric >= 0 and (j->'kpis'->>'co2_avoided_kg')::numeric >= 0);
  select count(*) into n from v_kpis;
  res := res || pg_temp.tc_row('TC-FR7-02','FR 7','Admin KPI view returns the live totals','1 row', n || ' row(s)', null, n >= 1);

  ------------------------------------------------------------------ Ask the Chef
  t0 := clock_timestamp();
  select count(*), count(*) filter (where not recipe_is_halal(rc.name, rc.ingredients)) into n, n2
    from suggest_recipes(array['egg','tomato','cheese'], 8) s join recipe rc on rc.recipe_id = s.recipe_id;
  ms := extract(epoch from clock_timestamp() - t0) * 1000;
  res := res || pg_temp.tc_row('TC-CHEF-01','Chef','"I have eggs, tomatoes and cheese" (English) returns halal recipes','≥ 1 recipe, 0 non-halal',
    n || ' recipes, ' || n2 || ' non-halal', round(ms), n > 0 and n2 = 0);

  select count(*), count(*) filter (where s.name !~ '[ء-ي]' or rc.name_ar is null) into n, n2
    from suggest_recipes(array['egg','tomato'], 8, null, null, true, true) s join recipe rc on rc.recipe_id = s.recipe_id;
  res := res || pg_temp.tc_row('TC-CHEF-02','Chef','"عندي بيض وطماطم" in Arabic returns translated recipes only','≥ 1 recipe, all in Arabic',
    n || ' recipes, ' || n2 || ' not in Arabic', null, n > 0 and n2 = 0);

  ------------------------------------------------------------------ NFR 3 validation
  begin
    begin insert into waste_record (quantity, waste_reason, inventory_id) values (-3, 'expired', inv_h); txt := 'accepted';
    exception when check_violation then txt := 'rejected'; end;
    res := res || pg_temp.tc_row('TC-NFR3-01','NFR 3','Waste record with a negative quantity','rejected', txt, null, txt = 'rejected');
    begin insert into waste_record (waste_date, quantity, waste_reason, inventory_id) values (current_date + 1, 3, 'expired', inv_h); txt := 'accepted';
    exception when check_violation then txt := 'rejected'; end;
    res := res || pg_temp.tc_row('TC-NFR3-02','NFR 3','Waste record dated in the future','rejected', txt, null, txt = 'rejected');
    begin update charity_profile set contact_email = 'not-an-email' where charity_id = ch_id; txt := 'accepted';
    exception when check_violation then txt := 'rejected'; end;
    res := res || pg_temp.tc_row('TC-NFR3-03','NFR 3','Charity e-mail without a valid format','rejected', txt, null, txt = 'rejected');
  end;

  ------------------------------------------------------------------ NFR 2 security (impersonating the test accounts)
  begin
    perform set_config('request.jwt.claims', json_build_object('sub', ch_uid, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';
    begin
      insert into inventory (batch_number, quantity, unit, expiry_date, food_item_id, branch_id)
      values ('TC-SEC', 1, 'kg', current_date + 3, f_milk, b_id);
      txt := 'accepted';
    exception when insufficient_privilege then txt := 'blocked by RLS';
    end;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then txt := 'error: ' || sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-NFR2-01','NFR 2','A charity account tries to add stock to a restaurant','blocked', txt, null, txt = 'blocked by RLS');
  end;

  begin
    perform set_config('request.jwt.claims', json_build_object('sub', ch_uid, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';
    begin
      update app_user set role_id = (select role_id from role where name = 'admin') where user_id = ch_uid;
      get diagnostics n = row_count;
      txt := case when n = 0 then 'blocked (0 rows)' else 'accepted' end;
    exception when insufficient_privilege or check_violation then txt := 'blocked by RLS';
    end;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then txt := 'error: ' || sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-NFR2-02','NFR 2','A user tries to make himself admin','blocked', txt, null, txt like 'blocked%');
  end;

  begin
    insert into donation (pickup_deadline, branch_id) values (now() + interval '6 hours', b_id) returning donation_id into don;
    insert into donation_item (quantity, unit, donation_id, inventory_id) values (5, 'meal', don, inv_h);
    insert into donation_allocation (donation_id, charity_id, quantity, status) values (don, ch_id, 5, 'proposed') returning allocation_id into alloc;
    perform set_config('request.jwt.claims', json_build_object('sub', drv_uid, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';
    update donation_allocation set status = 'rejected' where allocation_id = alloc;
    get diagnostics n = row_count;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then n := -1; end if;
    res := res || pg_temp.tc_row('TC-NFR2-03','NFR 2','A driver tries to reject a charity''s donation offer','blocked (0 rows)',
      case when n = 0 then 'blocked (0 rows)' when n < 0 then 'blocked (error)' else n || ' rows changed' end, null, n <= 0);
  end;

  begin
    perform set_config('request.jwt.claims', '{"role":"anon"}', true);
    execute 'set local role anon';
    begin
      select count(*) into n from app_user;
      txt := n || ' rows visible';
    exception when insufficient_privilege then txt := 'no access'; n := 0;
    end;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then txt := 'error: ' || sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-NFR2-04','NFR 2','A visitor who is not logged in reads the users table','0 rows', txt, null, txt in ('0 rows visible','no access'));
  end;

  begin
    select count(*) into n from pg_tables t where t.schemaname = 'public' and not t.rowsecurity;
    res := res || pg_temp.tc_row('TC-NFR2-05','NFR 2','Row Level Security is switched on for every table','0 tables without RLS', n || ' tables without RLS', null, n = 0);
  end;

  begin   -- a charity whose account is still pending cannot accept an offer
    insert into donation (pickup_deadline, branch_id) values (now() + interval '6 hours', b_id) returning donation_id into don;
    insert into donation_item (quantity, unit, donation_id, inventory_id) values (5, 'meal', don, inv_h);
    insert into donation_allocation (donation_id, charity_id, quantity, status) values (don, ch_id, 5, 'proposed') returning allocation_id into alloc;
    update charity_profile set verification_status = 'pending' where charity_id = ch_id;
    perform set_config('request.jwt.claims', json_build_object('sub', ch_uid, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';
    update donation_allocation set status = 'accepted' where allocation_id = alloc;
    get diagnostics n = row_count;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then n := -1; end if;
    res := res || pg_temp.tc_row('TC-NFR2-06','NFR 2','A charity whose account is pending tries to accept an offer','blocked (0 rows)',
      case when n = 0 then 'blocked (0 rows)' when n < 0 then 'blocked (error)' else n || ' rows changed' end, null, n <= 0);
  end;

  begin
    perform set_config('request.jwt.claims', json_build_object('sub', prov_uid, 'role', 'authenticated')::text, true);
    begin
      perform admin_dashboard();
      txt := 'accepted';
    exception when others then txt := 'blocked';
    end;
    raise exception 'TEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'TEST_ROLLBACK' then txt := 'error: ' || sqlerrm; end if;
    res := res || pg_temp.tc_row('TC-NFR2-07','NFR 2','A restaurant account opens the platform (admin) dashboard','blocked', txt, null, txt = 'blocked');
  end;
  perform set_config('request.jwt.claims', '', true);

  ------------------------------------------------------------------ NFR 1 performance (single request, live database)
  t0 := clock_timestamp();
  perform * from v_inventory_ai;
  ms := extract(epoch from clock_timestamp() - t0) * 1000;
  res := res || pg_temp.tc_row('TC-NFR1-01','NFR 1','Inventory screen query with both AI models','< 3000 ms', round(ms) || ' ms', round(ms), ms < 3000);
  t0 := clock_timestamp();
  perform dashboard_summary(b_id, 7);
  ms := extract(epoch from clock_timestamp() - t0) * 1000;
  res := res || pg_temp.tc_row('TC-NFR1-02','NFR 1','Restaurant dashboard (KPIs, charts, AI)','< 3000 ms', round(ms) || ' ms', round(ms), ms < 3000);
  t0 := clock_timestamp();
  perform * from suggest_recipes(array['egg','tomato','cheese'], 8);
  ms := extract(epoch from clock_timestamp() - t0) * 1000;
  res := res || pg_temp.tc_row('TC-NFR1-03','NFR 1','Ask the Chef answer (search in 12,000 recipes)','< 3000 ms', round(ms) || ' ms', round(ms), ms < 3000);

  raise exception 'SUITE_ROLLBACK';
  exception when others then
    if sqlerrm <> 'SUITE_ROLLBACK' then
      res := res || pg_temp.tc_row('SUITE', '-', 'The suite stopped with an error', 'no error', sqlerrm, null, false);
    end if;
  end;  -- ============ all test data is gone now

  insert into tc
  select r->>'id', r->>'req', r->>'title', r->>'expected', r->>'actual', (r->>'ms')::numeric, (r->>'pass')::boolean
  from jsonb_array_elements(res) r;
end $$;

select id, req, title, expected, actual, ms, case when pass then 'PASS' else 'FAIL' end as result from tc order by id;
