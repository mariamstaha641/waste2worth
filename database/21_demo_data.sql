-- =====================================================================
-- 21_demo_data.sql : realistic demo data that belongs ONLY to demo accounts
--
-- Creates 5 demo accounts (1 food provider, 3 charities, 1 driver) and
-- ~75 days of history for them: 2 organizations / 3 branches in
-- Alexandria, daily stock deliveries, waste, donations delivered by the
-- demo driver, monthly waste analyses, forecasts and notifications, plus a
-- few open items (offers waiting for the charity, jobs for the driver,
-- food about to expire, a waste spike yesterday).
--
-- New accounts stay empty: every screen of a provider, charity or driver is
-- filtered by its own branches / charity / deliveries, the demo driver jobs
-- are already assigned (so a new driver sees no open jobs), and waste-spike
-- alerts now go only to the branch's own owner/staff (fix below).
-- The admin dashboard is platform-wide, so it shows the demo data too.
--
-- The demo accounts have NO password. Set one with "Forgot password" in the
-- app; the e-mails are aliases of the team inbox (waste2worth.team1+…@gmail.com).
-- Run 21b_remove_demo_data.sql to delete everything this script adds.
-- Safe to run again: it removes the previous demo data first.
-- =====================================================================

-- 1) Waste-spike alerts only to the branch owner, its staff accounts and admins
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
    select distinct u.user_id, v_branch, 'waste_spike', 'Unusual waste spike detected',
           'Waste today is ' || round(v_today,1) || ' kg (normal ≈ ' || round(v_mu,1) || ' kg). Check storage and preparation.'
    from app_user u join role r using (role_id)
    where r.name = 'admin'
       or u.user_id = (select o.owner_id from branch b join organization o using (org_id) where b.branch_id = v_branch)
       or u.user_id in (select s.user_id from staff s where s.branch_id = v_branch and s.user_id is not null);
  end if;
  return new;
end $$;

-- 2) Remove an earlier run of this script
create or replace function public.remove_demo_data()
returns void language plpgsql security definer set search_path = public as $$
begin
  delete from donation where branch_id in (select b.branch_id from branch b join organization o using (org_id)
                                           where o.owner_id in (select id from auth.users where email like 'waste2worth.team1+%@gmail.com'));
  delete from organization where owner_id in (select id from auth.users where email like 'waste2worth.team1+%@gmail.com');
  delete from charity_profile where user_id in (select id from auth.users where email like 'waste2worth.team1+%@gmail.com');
  delete from auth.users where email like 'waste2worth.team1+%@gmail.com';
  delete from composting where method = 'bokashi' and quantity in (31.5, 44.0, 27.5);
end $$;
select public.remove_demo_data();

-- 3) The demo data
do $$
declare
  u_prov  uuid := 'd0000000-0000-4000-8000-000000000001';
  u_ch1   uuid := 'd0000000-0000-4000-8000-000000000002';
  u_ch2   uuid := 'd0000000-0000-4000-8000-000000000003';
  u_ch3   uuid := 'd0000000-0000-4000-8000-000000000004';
  u_drv   uuid := 'd0000000-0000-4000-8000-000000000005';
  o1 bigint; o2 bigint; b1 bigint; b2 bigint; b3 bigint;
  c1 bigint; c2 bigint; c3 bigint;
  zero uuid := '00000000-0000-0000-0000-000000000000';
  r record; d date; k int; did bigint; aid bigint; vid bigint; inv bigint; q numeric; ts timestamptz;
begin
  perform setseed(0.2026);

  -- accounts (through the real sign-up trigger; no password)
  insert into auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at,
                          raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
  select v.id, zero, 'authenticated', 'authenticated', v.email, '', now(), now() - interval '80 days', now(),
         '{"provider":"email","providers":["email"]}', v.meta::jsonb, '', '', '', ''
  from (values
    (u_prov, 'waste2worth.team1+provider@gmail.com', '{"first_name":"كريم","last_name":"سمير","role":"food_provider","phone":"01012345678"}'),
    (u_ch1,  'waste2worth.team1+charity@gmail.com',  '{"first_name":"منى","last_name":"حسن","role":"charity","org_name":"جمعية رغيف الخير","city":"Alexandria","phone":"01123456789"}'),
    (u_ch2,  'waste2worth.team1+charity2@gmail.com', '{"first_name":"سامي","last_name":"فؤاد","role":"charity","org_name":"دار السعادة للمسنين","city":"Alexandria","phone":"01223456789"}'),
    (u_ch3,  'waste2worth.team1+charity3@gmail.com', '{"first_name":"ريم","last_name":"عادل","role":"charity","org_name":"مؤسسة إيد في إيد","city":"Alexandria","phone":"01523456789"}'),
    (u_drv,  'waste2worth.team1+driver@gmail.com',   '{"first_name":"محمود","last_name":"عادل","role":"driver","phone":"01098765432"}')
  ) as v(id, email, meta);
  insert into auth.identities (provider_id, user_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  select u.id::text, u.id, jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true), 'email', now(), now(), now()
  from auth.users u where u.id in (u_prov, u_ch1, u_ch2, u_ch3, u_drv);
  update app_user set created_at = now() - interval '80 days' where user_id in (u_prov, u_ch1, u_ch2, u_ch3, u_drv);

  -- charities: verified, with needs, capacity and a real location in Alexandria
  update charity_profile set verification_status = 'verified', registration_number = 'DEMO-NGO-1', street = 'سبورتنج',
         beneficiary_capacity = 250, needed_categories = '{Prepared Food,Bakery,Vegetables}', latitude = 31.2190, longitude = 29.9420
   where user_id = u_ch1 returning charity_id into c1;
  update charity_profile set verification_status = 'verified', registration_number = 'DEMO-NGO-2', street = 'جليم',
         beneficiary_capacity = 60, needed_categories = '{Dairy,Fruits,Bakery}', latitude = 31.2410, longitude = 29.9640
   where user_id = u_ch2 returning charity_id into c2;
  update charity_profile set verification_status = 'verified', registration_number = 'DEMO-NGO-3', street = 'محرم بك',
         beneficiary_capacity = 400, needed_categories = '{Meat,Dairy,Vegetables,Prepared Food}', latitude = 31.1880, longitude = 29.9100
   where user_id = u_ch3 returning charity_id into c3;

  -- organizations and branches
  insert into organization (name, registration_number, type, street, city, governorate, owner_id, created_at)
  values ('مطاعم بيت الشيف', 'DEMO-CR-1001', 'restaurant', 'شارع فوزي معاذ', 'Alexandria', 'Alexandria', u_prov, now() - interval '79 days') returning org_id into o1;
  insert into organization (name, registration_number, type, street, city, governorate, owner_id, created_at)
  values ('ماركت النخيل', 'DEMO-CR-1002', 'supermarket', 'شارع جمال عبد الناصر', 'Alexandria', 'Alexandria', u_prov, now() - interval '79 days') returning org_id into o2;
  insert into branch (name, status, opening_hours, street, city, governorate, latitude, longitude, org_id)
  values ('بيت الشيف – سموحة', 'open', '10:00-01:00', 'ميدان فيكتور عمانويل', 'Alexandria', 'Alexandria', 31.2156, 29.9553, o1) returning branch_id into b1;
  insert into branch (name, status, opening_hours, street, city, governorate, latitude, longitude, org_id)
  values ('بيت الشيف – سيدي جابر', 'open', '10:00-01:00', 'شارع سيدي جابر', 'Alexandria', 'Alexandria', 31.2200, 29.9420, o1) returning branch_id into b2;
  insert into branch (name, status, opening_hours, street, city, governorate, latitude, longitude, org_id)
  values ('ماركت النخيل – ميامي', 'open', '08:00-23:00', 'شارع جمال عبد الناصر', 'Alexandria', 'Alexandria', 31.2668, 29.9944, o2) returning branch_id into b3;
  insert into branch_phone_number (branch_id, phone_number) values (b1, '034251177'), (b2, '034268890'), (b3, '035501234');
  insert into staff (full_name, job_title, hire_date, salary, branch_id) values
    ('أحمد فتحي', 'مدير الفرع', current_date - 400, 18000, b1), ('سارة محمود', 'مسؤولة المخزن', current_date - 300, 9500, b1), ('عمرو جمال', 'شيف', current_date - 350, 14000, b1),
    ('هاني رمضان', 'مدير الفرع', current_date - 380, 17500, b2), ('نهى سعيد', 'مسؤولة المخزن', current_date - 210, 9000, b2),
    ('خالد عبد الله', 'مدير الفرع', current_date - 500, 19000, b3), ('دينا مصطفى', 'مسؤولة المخزن', current_date - 260, 9000, b3), ('يوسف حمدي', 'كاشير', current_date - 120, 7500, b3);

  -- stop the workflow triggers while history is written (they check "now", not the past);
  -- the final state below is written exactly as the triggers would have left it
  alter table waste_record disable trigger user;
  alter table donation_item disable trigger user;
  alter table donation_allocation disable trigger user;
  alter table delivery disable trigger user;

  -- what each branch stocks: item, receive every N days, batch size range, shelf life (days), price
  create temp table plan (branch_id bigint, item text, every int, qmin numeric, qmax numeric, life int, price numeric) on commit drop;
  insert into plan
  select b, item, every, qmin * f, qmax * f, life, price
  from (values (b1, 1.0), (b2, 0.75)) as br(b, f),
       (values ('Koshari meal', 1, 90, 140, 2, 45), ('Rice with chicken', 1, 60, 100, 2, 85), ('Sandwich box', 1, 40, 70, 2, 55),
               ('Chicken breast', 2, 18, 30, 4, 190), ('Minced beef', 7, 20, 35, 30, 380), ('Tomatoes', 2, 25, 40, 6, 18),
               ('Lettuce', 2, 8, 14, 4, 25), ('Potatoes', 4, 40, 60, 20, 14), ('Baladi bread', 1, 250, 400, 2, 1),
               ('White cheese', 4, 8, 14, 14, 120), ('Yoghurt', 3, 40, 70, 10, 12)) as it(item, every, qmin, qmax, life, price)
  union all
  select b3, item, every, qmin, qmax, life, price
  from (values ('Fresh milk', 2, 60, 100, 7, 38), ('White cheese', 3, 15, 25, 14, 120), ('Yoghurt', 2, 120, 200, 10, 12),
               ('Bananas', 2, 40, 70, 7, 30), ('Oranges', 3, 50, 80, 12, 22), ('Strawberries', 3, 15, 25, 4, 60),
               ('Tomatoes', 2, 50, 80, 6, 18), ('Lettuce', 2, 15, 25, 4, 25), ('Potatoes', 4, 80, 120, 20, 14),
               ('Baladi bread', 1, 300, 500, 2, 1), ('Croissant', 1, 60, 100, 3, 15), ('Cake slice', 2, 30, 50, 4, 35),
               ('Chicken breast', 2, 30, 50, 4, 190), ('Fish fillet', 7, 25, 40, 30, 260)) as it(item, every, qmin, qmax, life, price);

  -- stock deliveries over the last 75 days (current stock = what is left of recent batches)
  insert into inventory (batch_number, quantity, unit, unit_price, expiry_date, received_date, food_item_id, branch_id)
  select 'DM' || p.branch_id || '-' || fi.food_item_id || '-' || to_char(g, 'YYMMDD'),
         round(case
           when g::date + p.life < current_date then 0                                     -- used up long ago
           else (p.qmin + random()::numeric * (p.qmax - p.qmin)) * greatest(.08, 1 - (current_date - g::date)::numeric / (p.life + 1) * (.55 + random()::numeric * .35))
         end, case when fi.unit in ('piece','meal','box') then 0 else 1 end),
         fi.unit, round(p.price * (.9 + random()::numeric * .2), 2), g::date + p.life, g::date, fi.food_item_id, p.branch_id
  from plan p join food_item fi on fi.name = p.item
  cross join generate_series(current_date - 75, current_date, interval '1 day') g
  where ((current_date - g::date) % p.every) = 0;

  -- keep the original batch size for history (waste and donations are a share of it)
  create temp table batch_size on commit drop as
  select i.inventory_id, i.branch_id, i.food_item_id, i.received_date, i.expiry_date, i.unit,
         round(p.qmin + random()::numeric * (p.qmax - p.qmin), 1) as size, fc.name as category
  from inventory i join food_item fi using (food_item_id) join food_category fc using (category_id)
  join plan p on p.branch_id = i.branch_id and p.item = fi.name
  where i.branch_id in (b1, b2, b3);

  -- waste: part of most batches, more on Thursday/Friday, reasons that fit the food
  insert into waste_record (waste_date, quantity, waste_reason, notes, staff_id, inventory_id)
  select wd, round(bs.size * (.03 + random()::numeric * .09) * case when extract(isodow from wd) in (4, 5) then 1.5 else 1 end,
                   case when bs.unit in ('piece','meal','box') then 0 else 1 end) + 1,
         case bs.category
           when 'Prepared Food' then (array['overproduction','plate_waste','overproduction','low_demand'])[1 + floor(random()::numeric * 4)::int]
           when 'Bakery'        then (array['expired','overproduction','low_demand'])[1 + floor(random()::numeric * 3)::int]
           when 'Meat'          then (array['storage_issue','expired','spoiled'])[1 + floor(random()::numeric * 3)::int]
           when 'Dairy'         then (array['expired','expired','damaged'])[1 + floor(random()::numeric * 3)::int]
           else (array['spoiled','expired','damaged','low_demand'])[1 + floor(random()::numeric * 4)::int] end,
         null,
         (select s.staff_id from staff s where s.branch_id = bs.branch_id order by s.staff_id offset 1 limit 1),
         bs.inventory_id
  from batch_size bs
  cross join lateral (select least(bs.expiry_date, current_date - 1, bs.received_date + 1 + floor(random()::numeric * greatest(1, bs.expiry_date - bs.received_date))::int) as wd) w
  where bs.received_date < current_date - 1
    and random()::numeric < case bs.category when 'Prepared Food' then .75 when 'Bakery' then .6 when 'Vegetables' then .45
                                     when 'Fruits' then .45 when 'Dairy' then .3 else .2 end;

  -- yesterday: a fridge failure at Smouha (shows as a waste spike and an alert)
  insert into waste_record (waste_date, quantity, waste_reason, notes, staff_id, inventory_id)
  select current_date - 1, 90, 'storage_issue', 'عطل في التلاجة – الفراخ باظت',
         (select min(staff_id) from staff where branch_id = b1), i.inventory_id
  from inventory i join food_item fi using (food_item_id)
  where i.branch_id = b1 and fi.name = 'Chicken breast' and i.received_date <= current_date - 1
  order by i.received_date desc limit 1;
  insert into waste_record (waste_date, quantity, waste_reason, notes, staff_id, inventory_id)
  select current_date - 1, 45, 'storage_issue', 'عطل في التلاجة – الجبنة',
         (select min(staff_id) from staff where branch_id = b1), i.inventory_id
  from inventory i join food_item fi using (food_item_id)
  where i.branch_id = b1 and fi.name = 'White cheese' and i.received_date <= current_date - 1
  order by i.received_date desc limit 1;

  -- composting of spoiled food (admin environment page)
  insert into composting (start_date, end_date, method, quantity, status) values
    (current_date - 50, current_date - 29, 'bokashi', 31.5, 'completed'),
    (current_date - 30, current_date - 9,  'bokashi', 44.0, 'completed'),
    (current_date - 8,  null,              'bokashi', 27.5, 'in_progress');
  update waste_record w set composting_id = (select composting_id from composting where method = 'bokashi' and quantity = 44.0)
  from inventory i where i.inventory_id = w.inventory_id and i.branch_id in (b1, b2, b3)
    and w.waste_reason in ('spoiled','expired') and w.waste_date between current_date - 30 and current_date - 9 and random()::numeric < .5;

  -- donations delivered over the last 60 days, every 3–5 days per branch, carried by the demo driver
  for r in
    select b, (now() - (n * interval '1 day') - interval '9 hours' + (random()::numeric * interval '3 hours')) as at
    from (values (b1), (b2), (b3)) v(b), generate_series(2, 60) n
    where (n + b::int) % (3 + (b::int % 3)) = 0
  loop
    insert into donation (donation_date, status, pickup_deadline, notes, branch_id)
    values (r.at, 'delivered', r.at + interval '6 hours', 'أكل زيادة آخر اليوم', r.b) returning donation_id into did;
    insert into donation_item (quantity, unit, donation_id, inventory_id)
    select round(bs.size * (.12 + random()::numeric * .18), case when bs.unit in ('piece','meal','box') then 0 else 1 end) + 1, bs.unit, did, bs.inventory_id
    from batch_size bs
    where bs.branch_id = r.b and bs.received_date <= r.at::date and bs.expiry_date >= r.at::date + 1
      and bs.category in ('Prepared Food','Bakery','Vegetables','Fruits','Dairy')
    order by random()::numeric limit 2;
    if not found then delete from donation where donation_id = did; continue; end if;
    insert into donation_allocation (allocation_date, quantity, status, match_score, donation_id, charity_id)
    select r.at + interval '25 minutes', sum(quantity), 'completed',
           round((72 + random()::numeric * 24)::numeric, 2),
           did, (array[c1, c1, c2, c3])[1 + floor(random()::numeric * 4)::int]
    from donation_item where donation_id = did returning allocation_id into aid;
    insert into delivery (pickup_time, delivery_time, status, fee, driver_name, driver_licence_number, vehicle_type, vehicle_number, vehicle_capacity, driver_id, allocation_id)
    values (r.at + interval '1 hour 10 minutes', r.at + interval '1 hour 50 minutes' + random()::numeric * interval '25 minutes', 'delivered',
            round((35 + random()::numeric * 30)::numeric, 0), 'محمود عادل', 'DL-482193', 'refrigerated_van', 'ط ع ر 4821', 500, u_drv, aid)
    returning delivery_id into vid;
    insert into food_safety_check (check_time, temperature_c, packaging_condition, food_condition, compliance_status, checked_by, delivery_id)
    values (r.at + interval '1 hour 5 minutes', round((2 + random()::numeric * 4)::numeric, 1), 'good', 'fresh', 'passed', u_drv, vid);
  end loop;
  insert into delivery_driver_phone_number (delivery_id, driver_phone_number)
  select dl.delivery_id, '01098765432' from delivery dl where dl.driver_id = u_drv;

  -- open work right now -------------------------------------------------
  -- (a) two offers waiting for the demo charity "جمعية رغيف الخير"
  foreach k in array array[1, 3] loop
    ts := now() - (k * interval '35 minutes');
    insert into donation (donation_date, status, pickup_deadline, notes, branch_id)
    values (ts, 'matched', ts + interval '7 hours', 'أكل زيادة من الغدا', case k when 1 then b1 else b3 end) returning donation_id into did;
    insert into donation_item (quantity, unit, donation_id, inventory_id)
    select least(i.quantity, case when i.unit in ('piece','meal','box') then 25 else 8 end), i.unit, did, i.inventory_id
    from inventory i join food_item fi using (food_item_id) join food_category fc using (category_id)
    where i.branch_id = case k when 1 then b1 else b3 end and i.quantity > 10 and i.expiry_date >= current_date + 1
      and fc.name in ('Prepared Food','Bakery','Vegetables','Dairy','Fruits')
    order by i.expiry_date, i.inventory_id limit 2;
    insert into donation_allocation (allocation_date, quantity, status, match_score, donation_id, charity_id)
    select ts + interval '5 minutes', sum(quantity), 'proposed', case k when 1 then 91.40 else 86.75 end, did, c1
    from donation_item where donation_id = did;
  end loop;
  -- (b) a job the demo driver has taken: waiting for the food-safety check
  ts := now() - interval '50 minutes';
  insert into donation (donation_date, status, pickup_deadline, notes, branch_id)
  values (ts, 'matched', ts + interval '6 hours', 'وجبات زيادة', b2) returning donation_id into did;
  insert into donation_item (quantity, unit, donation_id, inventory_id)
  select least(i.quantity, 20), i.unit, did, i.inventory_id
  from inventory i join food_item fi using (food_item_id)
  where i.branch_id = b2 and fi.name in ('Koshari meal','Rice with chicken') and i.quantity > 20 and i.expiry_date >= current_date + 1
  order by i.inventory_id desc limit 1;
  insert into donation_allocation (allocation_date, quantity, status, match_score, donation_id, charity_id)
  select ts + interval '5 minutes', sum(quantity), 'accepted', 88.20, did, c3 from donation_item where donation_id = did returning allocation_id into aid;
  insert into delivery (status, fee, driver_name, driver_licence_number, vehicle_type, vehicle_number, vehicle_capacity, driver_id, allocation_id)
  values ('scheduled', 45, 'محمود عادل', 'DL-482193', 'refrigerated_van', 'ط ع ر 4821', 500, u_drv, aid);
  -- (c) a delivery on the road now (safety check passed, stock already taken out)
  ts := now() - interval '2 hours';
  insert into donation (donation_date, status, pickup_deadline, notes, branch_id)
  values (ts, 'picked_up', ts + interval '6 hours', 'عيش وخضار', b3) returning donation_id into did;
  insert into donation_item (quantity, unit, donation_id, inventory_id)
  select least(i.quantity, 6), i.unit, did, i.inventory_id
  from inventory i join food_item fi using (food_item_id)
  where i.branch_id = b3 and fi.name in ('Tomatoes','Bananas') and i.quantity > 6 and i.expiry_date >= current_date + 1
  order by i.inventory_id desc limit 2;
  update inventory i set quantity = i.quantity - di.quantity from donation_item di where di.donation_id = did and di.inventory_id = i.inventory_id;
  insert into donation_allocation (allocation_date, quantity, status, match_score, donation_id, charity_id)
  select ts + interval '5 minutes', sum(quantity), 'accepted', 84.10, did, c2 from donation_item where donation_id = did returning allocation_id into aid;
  insert into delivery (pickup_time, status, fee, driver_name, driver_licence_number, vehicle_type, vehicle_number, vehicle_capacity, driver_id, allocation_id)
  values (now() - interval '25 minutes', 'in_transit', 50, 'محمود عادل', 'DL-482193', 'refrigerated_van', 'ط ع ر 4821', 500, u_drv, aid) returning delivery_id into vid;
  insert into food_safety_check (check_time, temperature_c, packaging_condition, food_condition, compliance_status, checked_by, delivery_id)
  values (now() - interval '30 minutes', 4.5, 'good', 'fresh', 'passed', u_drv, vid);
  insert into delivery_driver_phone_number (delivery_id, driver_phone_number) values (vid, '01098765432');

  alter table waste_record enable trigger user;
  alter table donation_item enable trigger user;
  alter table donation_allocation enable trigger user;
  alter table delivery enable trigger user;

  -- monthly waste analyses and carbon reports (last 2 full months)
  insert into waste_analysis (analysis_date, period_start, period_end, branch_id, identified_patterns, root_cause)
  select (m + interval '1 month')::date, m::date, (m + interval '1 month - 1 day')::date, b,
         case when b = b3 then 'Most waste is bread, fruit and dairy close to expiry; peaks on Friday'
              else 'Prepared meals left at closing, higher on Thursday and Friday' end,
         case when b = b3 then 'Orders are fixed every day instead of following demand'
              else 'Cooking the same quantity every day regardless of demand' end
  from (values (b1), (b2), (b3)) v(b),
       generate_series(date_trunc('month', current_date) - interval '2 months', date_trunc('month', current_date) - interval '1 month', interval '1 month') m;
  insert into analyzed_in (waste_id, analysis_id)
  select w.waste_id, wa.analysis_id from waste_record w join inventory i using (inventory_id)
  join waste_analysis wa on wa.branch_id = i.branch_id and w.waste_date between wa.period_start and wa.period_end
  where i.branch_id in (b1, b2, b3);
  insert into carbon_report (report_date, report_period, analysis_id)
  select analysis_date, 'monthly', analysis_id from waste_analysis where branch_id in (b1, b2, b3);

  -- forecasts of the last 4 weeks with the demand that really happened (reports: forecast vs actual)
  insert into demand_forecast (forecast_date, period, predicted_quantity, actual_quantity, confidence_level, model_version, food_item_id, branch_id, created_at)
  select g::date, 'daily', p.pred, round(p.pred * (.82 + random()::numeric * .36), 1), 0.869, 'dt-v1', u.food_item_id, u.branch_id, g - interval '1 day'
  from (select distinct branch_id, food_item_id from inventory where branch_id in (b1, b2, b3)) u
  join branch b on b.branch_id = u.branch_id join organization o using (org_id)
  join food_item fi on fi.food_item_id = u.food_item_id join food_category c using (category_id)
  cross join generate_series(current_date - 28, current_date - 1, interval '1 day') g
  cross join lateral (select round(public.ml_daily_demand(public.business_type_for(o.type), c.name, null, null, public.category_storage_temp(c.name),
                                   'No', 'Sunny', extract(month from g)::int, (extract(isodow from g)::int - 1))
                      / greatest((select count(*) from (select distinct food_item_id from inventory i2 join food_item f2 using (food_item_id)
                                   where i2.branch_id = u.branch_id and f2.category_id = fi.category_id) z), 1), 1) as pred) p;

  -- notifications for the demo accounts
  insert into notification (user_id, branch_id, type, title, body, is_read, created_at) values
    (u_prov, b1, 'waste_spike', 'الهدر زاد فجأة في سموحة', 'إمبارح الهدر كان أعلى من المعتاد بكتير بسبب عطل في التلاجة (فراخ وجبنة). راجع التبريد.', false, now() - interval '14 hours'),
    (u_prov, b3, 'expiry', 'أصناف بتخلص بكرة', 'فيه عيش وفراولة وخس صلاحيتهم بتخلص بكرة في ماركت النخيل. اعمل خصم أو اتبرع بيهم.', false, now() - interval '3 hours'),
    (u_prov, b2, 'donation', 'مؤسسة إيد في إيد وافقت على التبرع', 'السواق محمود عادل هيستلم الوجبات من سيدي جابر النهارده.', false, now() - interval '40 minutes'),
    (u_prov, b3, 'delivery', 'التبرع في الطريق', 'محمود عادل استلم العيش والخضار وفي الطريق لدار السعادة للمسنين.', true, now() - interval '25 minutes'),
    (u_prov, b1, 'donation', 'التبرع اتسلّم', 'جمعية رغيف الخير استلمت الوجبات من سموحة.', true, now() - interval '3 days'),
    (u_ch1, null, 'donation', 'عرض تبرع جديد', 'بيت الشيف – سموحة عنده وجبات زيادة مستنية موافقتك.', false, now() - interval '30 minutes'),
    (u_ch1, null, 'donation', 'عرض تبرع جديد', 'ماركت النخيل – ميامي عنده عيش وخضار زيادة مستنيين موافقتك.', false, now() - interval '100 minutes'),
    (u_ch1, null, 'delivery', 'التبرع وصل', 'وصلك تبرع من بيت الشيف – سموحة.', true, now() - interval '3 days'),
    (u_ch2, null, 'delivery', 'التبرع في الطريق', 'محمود عادل جايلك بعيش وخضار من ماركت النخيل.', false, now() - interval '25 minutes'),
    (u_ch3, null, 'donation', 'تم قبول التبرع', 'الوجبات من بيت الشيف – سيدي جابر هتوصل النهارده.', false, now() - interval '40 minutes'),
    (u_drv, b2, 'delivery', 'مهمة توصيل جديدة', 'استلم الوجبات من بيت الشيف – سيدي جابر وسلّمها لمؤسسة إيد في إيد. اعمل فحص السلامة الأول.', false, now() - interval '40 minutes'),
    (u_drv, b3, 'delivery', 'التوصيل الحالي', 'في الطريق لدار السعادة للمسنين.', true, now() - interval '25 minutes');
end $$;

-- 4) The AI parts that run on the live data
select public.refresh_forecasts(7);
select public.suggest_discounts();

-- 5) Check
select (select count(*) from organization o join auth.users u on u.id = o.owner_id where u.email like 'waste2worth.team1+%') as demo_orgs,
       (select count(*) from inventory i join branch b using (branch_id) join organization o using (org_id) join auth.users u on u.id = o.owner_id where u.email like 'waste2worth.team1+%') as batches,
       (select count(*) from waste_record w join inventory i using (inventory_id) join branch b using (branch_id) join organization o using (org_id) join auth.users u on u.id = o.owner_id where u.email like 'waste2worth.team1+%') as waste_records,
       (select count(*) from donation d join branch b using (branch_id) join organization o using (org_id) join auth.users u on u.id = o.owner_id where u.email like 'waste2worth.team1+%') as donations,
       (select count(*) from delivery where driver_id = 'd0000000-0000-4000-8000-000000000005') as deliveries,
       (select count(*) from delivery where driver_id is null and status = 'scheduled') as open_unassigned_jobs;
