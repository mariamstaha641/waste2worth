-- =====================================================================
-- 04_seed.sql : demo data for the pilot (Alexandria & Cairo)
-- Run once on an empty database, after 01–03.
-- =====================================================================
select setseed(0.42);

-- Food categories (same 6 categories as the Kaggle dataset)
-- co2_factor_kg = approx. kg CO2e per kg of food (life-cycle averages)
insert into food_category (name, description, co2_factor_kg) values
 ('Bakery',        'Bread, pastries, cakes',             1.6),
 ('Dairy',         'Milk, cheese, yoghurt',              3.2),
 ('Fruits',        'Fresh fruits',                       0.9),
 ('Meat',          'Beef, chicken, fish',               20.0),
 ('Vegetables',    'Fresh vegetables',                   0.7),
 ('Prepared Food', 'Cooked meals ready to eat',          4.0)
on conflict (name) do nothing;

insert into food_item (name, unit, storage_requirements, category_id)
select v.name, v.unit, v.storage, c.category_id
from (values
 ('Baladi bread','piece','ambient','Bakery'), ('Croissant','piece','ambient','Bakery'), ('Cake slice','piece','chilled','Bakery'),
 ('Fresh milk','l','chilled','Dairy'), ('White cheese','kg','chilled','Dairy'), ('Yoghurt','piece','chilled','Dairy'),
 ('Bananas','kg','ambient','Fruits'), ('Oranges','kg','ambient','Fruits'), ('Strawberries','kg','chilled','Fruits'),
 ('Chicken breast','kg','chilled','Meat'), ('Minced beef','kg','frozen','Meat'), ('Fish fillet','kg','frozen','Meat'),
 ('Tomatoes','kg','ambient','Vegetables'), ('Lettuce','kg','chilled','Vegetables'), ('Potatoes','kg','ambient','Vegetables'),
 ('Koshari meal','meal','chilled','Prepared Food'), ('Rice with chicken','meal','chilled','Prepared Food'), ('Sandwich box','box','chilled','Prepared Food')
) as v(name, unit, storage, cat)
join food_category c on c.name = v.cat
on conflict do nothing;

-- Organizations & branches
insert into organization (name, registration_number, type, street, city, governorate) values
 ('Nile Bites Restaurants', 'CR-10021', 'restaurant',  'Fouad St',         'Alexandria', 'Alexandria'),
 ('FreshMart Supermarkets', 'CR-20455', 'supermarket', 'Gamal Abdel Nasser','Alexandria', 'Alexandria'),
 ('Sea View Hotel',         'CR-30987', 'hotel',       'Corniche',         'Alexandria', 'Alexandria'),
 ('Campus Cafeteria AASTMT','CR-41210', 'cafeteria',   'Abu Qir',          'Alexandria', 'Alexandria'),
 ('Cairo Cloud Kitchen',    'CR-55003', 'cloud_kitchen','Tahrir St',       'Cairo',      'Cairo');

insert into branch (name, status, opening_hours, street, city, governorate, latitude, longitude, org_id)
select v.name, 'open', v.hours, v.street, v.city, v.gov, v.lat, v.lng, o.org_id
from (values
 ('Nile Bites – Smouha',     '10:00-01:00','Victor Emmanuel Sq','Alexandria','Alexandria',31.2156,29.9553,'Nile Bites Restaurants'),
 ('Nile Bites – Sidi Gaber', '10:00-01:00','Sidi Gaber',        'Alexandria','Alexandria',31.2200,29.9420,'Nile Bites Restaurants'),
 ('FreshMart – Miami',       '08:00-23:00','Gamal Abdel Nasser','Alexandria','Alexandria',31.2668,29.9944,'FreshMart Supermarkets'),
 ('FreshMart – Roushdy',     '08:00-23:00','Syria St',          'Alexandria','Alexandria',31.2280,29.9550,'FreshMart Supermarkets'),
 ('Sea View Hotel Kitchen',  '24h',        'Corniche',          'Alexandria','Alexandria',31.2400,29.9650,'Sea View Hotel'),
 ('AASTMT Abu Qir Cafeteria','08:00-18:00','Abu Qir',           'Alexandria','Alexandria',31.3090,30.0640,'Campus Cafeteria AASTMT'),
 ('Cairo Cloud Kitchen',     '11:00-03:00','Tahrir St',         'Cairo',     'Cairo',     30.0444,31.2357,'Cairo Cloud Kitchen')
) as v(name,hours,street,city,gov,lat,lng,org)
join organization o on o.name = v.org;

insert into branch_phone_number (branch_id, phone_number)
select branch_id, '+2034' || lpad((branch_id * 1371 % 1000000)::text, 6, '0') from branch;

insert into staff (full_name, job_title, hire_date, salary, branch_id)
select n.full_name, n.title, current_date - (300 + b.branch_id::int * 20), n.salary, b.branch_id
from branch b
cross join (values ('Branch Manager', 'Manager', 18000), ('Inventory Clerk', 'Clerk', 9000), ('Head Chef', 'Chef', 14000)) as t(full_name, title, salary)
cross join lateral (select t.full_name || ' ' || b.branch_id as full_name, t.title, t.salary) n;

-- Charities (verified ones are used by the matching function)
insert into charity_profile (name, registration_number, contact_email, verification_status, street, city, governorate,
                             beneficiary_capacity, needed_categories, latitude, longitude) values
 ('Resala – Alexandria',          'NGO-1001','alex@resala.example',   'verified','Sporting',     'Alexandria','Alexandria',300,'{Prepared Food,Bakery,Vegetables}',31.2190,29.9420),
 ('Egyptian Food Bank – Alex',    'NGO-1002','alex@efb.example',      'verified','Moharam Bek',  'Alexandria','Alexandria',800,'{Dairy,Meat,Vegetables,Fruits}',  31.1880,29.9100),
 ('Orphans Care Home',            'NGO-1003','care@orphans.example',  'verified','Asafra',       'Alexandria','Alexandria', 60,'{Dairy,Fruits,Bakery}',           31.2780,30.0130),
 ('Senior Citizens House',        'NGO-1004','info@seniors.example',  'verified','Gleem',        'Alexandria','Alexandria', 45,'{Prepared Food,Dairy}',           31.2410,29.9640),
 ('Masr El Kheir – Cairo',        'NGO-2001','cairo@mek.example',     'verified','Downtown',     'Cairo',     'Cairo',     500,'{Prepared Food,Meat,Bakery}',     30.0480,31.2400),
 ('Hope Shelter',                 'NGO-1005','hope@shelter.example',  'pending', 'Agami',        'Alexandria','Alexandria', 80,'{Prepared Food}',                 31.1000,29.7600);

-- Inventory: one batch per branch per item every ~6 days over the last 120 days
insert into inventory (batch_number, quantity, unit, unit_price, expiry_date, received_date, food_item_id, branch_id)
select 'B' || b.branch_id || '-' || fi.food_item_id || '-' || to_char(d, 'YYMMDD'),
       round((10 + random() * 90)::numeric, 1),
       fi.unit,
       round((case c.name when 'Meat' then 180 when 'Dairy' then 45 when 'Prepared Food' then 60
                          when 'Bakery' then 8 when 'Fruits' then 30 else 15 end * (0.8 + random()*0.4))::numeric, 2),
       d::date + case c.name when 'Bakery' then 3 when 'Dairy' then 10 when 'Fruits' then 7 when 'Meat' then 5
                             when 'Vegetables' then 6 else 2 end,
       d::date,
       fi.food_item_id, b.branch_id
from branch b
cross join food_item fi
join food_category c using (category_id)
cross join generate_series(current_date - 120, current_date, interval '6 days') d
where random() < 0.55;

-- Waste records (~35% of batches have some waste; reasons follow the dataset categories)
insert into waste_record (waste_date, quantity, waste_reason, notes, staff_id, inventory_id)
select least(i.expiry_date, current_date),
       round((i.quantity * (0.03 + random() * 0.30))::numeric, 2),
       (array['expired','overproduction','low_demand','storage_issue','expired','overproduction'])[1 + floor(random()*6)::int],
       null,
       (select s.staff_id from staff s where s.branch_id = i.branch_id order by s.staff_id limit 1 offset 1),
       i.inventory_id
from inventory i
where random() < 0.35 and i.received_date < current_date;

-- A visible spike yesterday at FreshMart – Miami (for the alert demo)
insert into waste_record (waste_date, quantity, waste_reason, notes, inventory_id)
select current_date - 1, 95, 'storage_issue', 'Fridge failure – demo spike', i.inventory_id
from inventory i join branch b using (branch_id)
where b.name = 'FreshMart – Miami' order by i.received_date desc limit 1;

-- Composting of some expired / spoiled waste
insert into composting (start_date, end_date, method, quantity, status)
select current_date - g*14, case when g > 1 then current_date - g*14 + 21 end, 'aerobic', 40 + g*5,
       case when g > 1 then 'completed' else 'in_progress' end
from generate_series(1, 6) g;
update waste_record w set composting_id = (select composting_id from composting order by random() limit 1)
where w.waste_reason in ('expired','storage_issue') and random() < 0.3;

-- Donations from recent surplus
insert into donation (donation_date, status, pickup_deadline, notes, branch_id)
select ts, case when ts < now() - interval '2 days' then 'delivered' when random() < 0.5 then 'matched' else 'available' end,
       ts + interval '6 hours', 'Surplus at end of service', b.branch_id
from branch b
cross join generate_series(now() - interval '60 days', now(), interval '5 days') ts
where random() < 0.6;

insert into donation_item (quantity, unit, donation_id, inventory_id)
select round((5 + random()*25)::numeric, 1), i.unit, d.donation_id, i.inventory_id
from donation d
cross join lateral (select * from inventory i where i.branch_id = d.branch_id
                    and i.received_date <= d.donation_date::date order by i.received_date desc, random() limit 2) i;

-- Allocate each non-available donation to the best matching charity
insert into donation_allocation (allocation_date, quantity, status, match_score, donation_id, charity_id)
select d.donation_date + interval '20 minutes',
       (select sum(quantity) from donation_item where donation_id = d.donation_id),
       case d.status when 'delivered' then 'completed' else 'accepted' end,
       m.score, d.donation_id, m.charity_id
from donation d
cross join lateral (select * from public.match_charities(d.donation_id) limit 1) m
where d.status <> 'available';

insert into delivery (pickup_time, delivery_time, status, fee, driver_name, driver_licence_number,
                      vehicle_type, vehicle_number, vehicle_capacity, allocation_id)
select a.allocation_date + interval '1 hour',
       case when d.status = 'delivered' then a.allocation_date + interval '1 hour 40 minutes' end,
       case when d.status = 'delivered' then 'delivered' else 'scheduled' end,
       round((30 + random()*40)::numeric, 0),
       (array['Mahmoud Ali','Karim Samir','Youssef Adel','Omar Hany'])[1 + floor(random()*4)::int],
       'DL-' || (100000 + floor(random()*899999))::int,
       (array['refrigerated_van','van','car'])[1 + floor(random()*3)::int],
       'ALX ' || (1000 + floor(random()*8999))::int,
       500, a.allocation_id
from donation_allocation a join donation d using (donation_id);

insert into delivery_driver_phone_number (delivery_id, driver_phone_number)
select delivery_id, '+2010' || lpad((delivery_id * 7919 % 100000000)::text, 8, '0') from delivery;

insert into food_safety_check (check_time, temperature_c, packaging_condition, food_condition, compliance_status, delivery_id)
select pickup_time, round((2 + random()*5)::numeric, 1), 'good', 'fresh', 'passed', delivery_id
from delivery where status = 'delivered';

-- Monthly waste analyses + carbon reports per branch (last 3 months)
insert into waste_analysis (analysis_date, period_start, period_end, branch_id, identified_patterns, root_cause)
select (m + interval '1 month')::date, m::date, (m + interval '1 month - 1 day')::date, b.branch_id,
       'Highest waste on weekends; dairy and prepared food dominate',
       'Overproduction before weekends and short shelf life items'
from branch b
cross join generate_series(date_trunc('month', current_date) - interval '3 months',
                           date_trunc('month', current_date) - interval '1 month', interval '1 month') m;

insert into analyzed_in (waste_id, analysis_id)
select w.waste_id, wa.analysis_id
from waste_record w join inventory i using (inventory_id)
join waste_analysis wa on wa.branch_id = i.branch_id and w.waste_date between wa.period_start and wa.period_end;

insert into carbon_report (report_date, report_period, analysis_id)
select analysis_date, 'monthly', analysis_id from waste_analysis;

-- Price discount suggestions for items expiring soon (FR 4)
select public.suggest_discounts();

-- Demand forecasts (placeholder model v0 – replaced by the ML model output later)
insert into demand_forecast (forecast_date, period, predicted_quantity, actual_quantity, confidence_level, model_version, food_item_id, branch_id)
select d::date, 'daily',
       round((30 + random()*40)::numeric, 1),
       case when d < current_date then round((30 + random()*40)::numeric, 1) end,
       round((0.7 + random()*0.25)::numeric, 3), 'baseline-v0', fi.food_item_id, b.branch_id
from branch b cross join food_item fi
cross join generate_series(current_date - 14, current_date + 7, interval '1 day') d
where b.branch_id <= 3;
