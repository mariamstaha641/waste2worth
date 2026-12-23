-- =====================================================================
-- Waste2Worth – Food Waste Reduction System
-- 01_schema.sql : tables, keys and validation rules
-- Source: Phase 2 relational schema (picture 11) + entity list (DB analysis)
-- Target: Supabase (PostgreSQL 15+)
-- =====================================================================
-- Notes on mapping from the Phase 2 design
--  * User.U_Password_hash  -> handled by Supabase Auth (auth.users); app_user.user_id = auth.users.id
--  * Multivalued attributes (User/Branch/Driver phone numbers) -> separate tables, as in the design
--  * Derived attributes (Days_to_Expiry, Discounted_price, total_waste_quantity,
--    total_CO2_Emission) -> generated column or views in 03_views.sql
--  * Additions needed for the functional requirements are marked  -- [added]
-- =====================================================================

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------------
-- 1. Users & roles
-- ---------------------------------------------------------------------
create table if not exists role (
    role_id        smallint generated always as identity primary key,
    name           text not null unique
                   check (name in ('admin','food_provider','staff','charity','driver')),
    description    text,
    access_level   smallint not null default 1 check (access_level between 1 and 5)
);

create table if not exists app_user (
    user_id         uuid primary key references auth.users(id) on delete cascade,
    first_name      text not null check (length(trim(first_name)) > 0),
    last_name       text not null check (length(trim(last_name)) > 0),
    email           text not null unique check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
    account_status  text not null default 'active'
                    check (account_status in ('active','pending','suspended')),
    created_at      timestamptz not null default now(),
    role_id         smallint not null references role(role_id)
);

create table if not exists user_phone_number (
    user_id       uuid not null references app_user(user_id) on delete cascade,
    phone_number  text not null check (phone_number ~ '^\+?[0-9]{8,15}$'),
    primary key (user_id, phone_number)
);

-- ---------------------------------------------------------------------
-- 2. Organizations, branches, staff
-- ---------------------------------------------------------------------
create table if not exists organization (
    org_id               bigint generated always as identity primary key,
    name                 text not null,
    registration_number  text unique,
    type                 text not null
                         check (type in ('restaurant','hotel','supermarket','cafeteria','cloud_kitchen','household','other')),
    street               text,
    city                 text,
    governorate          text,
    owner_id             uuid references app_user(user_id) on delete set null,   -- [added] provider account that owns the org
    created_at           timestamptz not null default now()
);

create table if not exists branch (
    branch_id      bigint generated always as identity primary key,
    name           text not null,
    status         text not null default 'open' check (status in ('open','closed','inactive')),
    opening_hours  text,
    street         text,
    city           text,
    governorate    text,
    latitude       numeric(9,6) check (latitude between -90 and 90),     -- [added] for charity matching & routing (FR 5, FR 6)
    longitude      numeric(9,6) check (longitude between -180 and 180), -- [added]
    org_id         bigint not null references organization(org_id) on delete cascade
);

create table if not exists branch_phone_number (
    branch_id     bigint not null references branch(branch_id) on delete cascade,
    phone_number  text not null check (phone_number ~ '^\+?[0-9]{8,15}$'),
    primary key (branch_id, phone_number)
);

create table if not exists staff (
    staff_id           bigint generated always as identity primary key,
    full_name          text not null,                                     -- [added] staff can exist before they get an app account
    job_title          text not null,
    hire_date          date not null default current_date,
    salary             numeric(10,2) check (salary >= 0),
    employment_status  text not null default 'active'
                       check (employment_status in ('active','on_leave','terminated')),
    branch_id          bigint not null references branch(branch_id) on delete cascade,
    user_id            uuid unique references app_user(user_id) on delete set null
);

-- ---------------------------------------------------------------------
-- 3. Charities
-- ---------------------------------------------------------------------
create table if not exists charity_profile (
    charity_id            bigint generated always as identity primary key,
    name                  text not null,
    registration_number   text unique,
    contact_email         text check (contact_email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
    verification_status   text not null default 'pending'
                          check (verification_status in ('pending','verified','rejected')),
    street                text,
    city                  text,
    governorate           text,
    beneficiary_capacity  integer check (beneficiary_capacity >= 0),       -- [added] from entity list, used in matching
    needed_categories     text[] default '{}',                             -- [added] food types the charity needs (FR 5)
    latitude              numeric(9,6) check (latitude between -90 and 90),
    longitude             numeric(9,6) check (longitude between -180 and 180),
    user_id               uuid unique references app_user(user_id) on delete set null
);

-- ---------------------------------------------------------------------
-- 4. Food catalogue & inventory
-- ---------------------------------------------------------------------
create table if not exists food_category (
    category_id        smallint generated always as identity primary key,
    name               text not null unique,
    description        text,
    co2_factor_kg      numeric(6,2) not null default 2.5 check (co2_factor_kg >= 0)  -- [added] kg CO2e per kg wasted (carbon report, FR 7)
);

create table if not exists food_item (
    food_item_id          bigint generated always as identity primary key,
    name                  text not null,
    description           text,
    unit                  text not null default 'kg' check (unit in ('kg','g','l','ml','piece','meal','box')),
    storage_requirements  text check (storage_requirements in ('ambient','chilled','frozen')),
    category_id           smallint not null references food_category(category_id),
    unique (name, category_id)
);

create table if not exists inventory (
    inventory_id   bigint generated always as identity primary key,
    batch_number   text not null,
    quantity       numeric(10,2) not null check (quantity >= 0),
    unit           text not null default 'kg' check (unit in ('kg','g','l','ml','piece','meal','box')),
    unit_price     numeric(10,2) check (unit_price >= 0),                  -- [added] needed for discount suggestions (FR 4)
    expiry_date    date not null,
    received_date  date not null default current_date,
    food_item_id   bigint not null references food_item(food_item_id),
    branch_id      bigint not null references branch(branch_id) on delete cascade,
    check (expiry_date >= received_date),
    unique (branch_id, batch_number)
);

create table if not exists price_discount (
    discount_id      bigint generated always as identity primary key,
    percentage       numeric(5,2) not null check (percentage > 0 and percentage < 100),
    original_price   numeric(10,2) not null check (original_price > 0),
    discounted_price numeric(10,2) generated always as (round(original_price * (1 - percentage / 100), 2)) stored, -- derived
    start_date       date not null default current_date,
    end_date         date not null,
    status           text not null default 'suggested'
                     check (status in ('suggested','approved','rejected','expired')),
    inventory_id     bigint not null references inventory(inventory_id) on delete cascade,
    check (end_date >= start_date)
);

-- ---------------------------------------------------------------------
-- 5. Waste, composting, analysis, carbon report
-- ---------------------------------------------------------------------
create table if not exists composting (
    composting_id  bigint generated always as identity primary key,
    start_date     date not null default current_date,
    end_date       date,
    method         text not null check (method in ('aerobic','vermicomposting','anaerobic_digestion','bokashi')),
    quantity       numeric(10,2) not null check (quantity > 0),
    status         text not null default 'in_progress' check (status in ('in_progress','completed','failed')),
    check (end_date is null or end_date >= start_date)
);

create table if not exists waste_record (
    waste_id       bigint generated always as identity primary key,
    waste_date     date not null default current_date check (waste_date <= current_date),
    quantity       numeric(10,2) not null check (quantity > 0),
    waste_reason   text not null
                   check (waste_reason in ('expired','overproduction','low_demand','storage_issue','spoiled','plate_waste','damaged','other')),
    notes          text,
    staff_id       bigint references staff(staff_id) on delete set null,
    inventory_id   bigint not null references inventory(inventory_id) on delete cascade,
    composting_id  bigint references composting(composting_id) on delete set null
);

create table if not exists waste_analysis (
    analysis_id    bigint generated always as identity primary key,
    analysis_date  date not null default current_date,
    period_start   date not null,
    period_end     date not null,
    branch_id      bigint references branch(branch_id) on delete cascade,  -- [added] analysis per branch
    identified_patterns text,                                              -- [added] from entity list
    root_cause     text,                                                   -- [added] from entity list
    check (period_end >= period_start)
);

create table if not exists analyzed_in (
    waste_id     bigint not null references waste_record(waste_id) on delete cascade,
    analysis_id  bigint not null references waste_analysis(analysis_id) on delete cascade,
    primary key (waste_id, analysis_id)
);

create table if not exists carbon_report (
    report_id     bigint generated always as identity primary key,
    report_date   date not null default current_date,
    report_period text not null check (report_period in ('weekly','monthly','quarterly','yearly')),
    analysis_id   bigint not null references waste_analysis(analysis_id) on delete cascade
);

-- ---------------------------------------------------------------------
-- 6. Demand forecasting (filled by the AI model)
-- ---------------------------------------------------------------------
create table if not exists demand_forecast (
    forecast_id         bigint generated always as identity primary key,
    forecast_date       date not null,
    period              text not null default 'daily' check (period in ('daily','weekly','monthly')),
    predicted_quantity  numeric(10,2) not null check (predicted_quantity >= 0),
    actual_quantity     numeric(10,2) check (actual_quantity >= 0),        -- [added] to measure forecast error (Objective 4)
    confidence_level    numeric(4,3) check (confidence_level between 0 and 1),
    model_version       text not null,
    food_item_id        bigint not null references food_item(food_item_id) on delete cascade,
    branch_id           bigint references branch(branch_id) on delete cascade, -- [added]
    created_at          timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 7. Donations, allocation, delivery
-- ---------------------------------------------------------------------
create table if not exists donation (
    donation_id      bigint generated always as identity primary key,
    donation_date    timestamptz not null default now(),
    status           text not null default 'available'
                     check (status in ('available','matched','picked_up','delivered','cancelled','expired')),
    pickup_deadline  timestamptz not null,
    notes            text,
    branch_id        bigint not null references branch(branch_id) on delete cascade,
    check (pickup_deadline > donation_date)
);

create table if not exists donation_item (
    item_id       bigint generated always as identity primary key,
    notes         text,
    quantity      numeric(10,2) not null check (quantity > 0),
    unit          text not null default 'kg' check (unit in ('kg','g','l','ml','piece','meal','box')),
    donation_id   bigint not null references donation(donation_id) on delete cascade,
    inventory_id  bigint not null references inventory(inventory_id)
);

create table if not exists donation_allocation (
    allocation_id    bigint generated always as identity primary key,
    allocation_date  timestamptz not null default now(),
    quantity         numeric(10,2) not null check (quantity > 0),
    status           text not null default 'proposed'
                     check (status in ('proposed','accepted','rejected','completed')),
    match_score      numeric(5,2) check (match_score between 0 and 100),   -- [added] output of the matching model (FR 5)
    donation_id      bigint not null references donation(donation_id) on delete cascade,
    charity_id       bigint not null references charity_profile(charity_id) on delete cascade
);

create table if not exists delivery (
    delivery_id            bigint generated always as identity primary key,
    tracking_number        text not null unique default ('W2W-' || upper(substr(md5(random()::text), 1, 8))),
    pickup_time            timestamptz,
    delivery_time          timestamptz,
    status                 text not null default 'scheduled'
                           check (status in ('scheduled','picked_up','in_transit','delivered','failed')),
    fee                    numeric(8,2) not null default 0 check (fee >= 0),
    driver_name            text,
    driver_licence_number  text,
    vehicle_type           text check (vehicle_type in ('car','van','refrigerated_van','motorcycle','truck')),
    vehicle_number         text,
    vehicle_capacity       numeric(8,2) check (vehicle_capacity > 0),
    driver_id              uuid references app_user(user_id) on delete set null, -- [added] driver account
    allocation_id          bigint not null unique references donation_allocation(allocation_id) on delete cascade,
    check (delivery_time is null or pickup_time is null or delivery_time >= pickup_time)
);

create table if not exists delivery_driver_phone_number (
    delivery_id         bigint not null references delivery(delivery_id) on delete cascade,
    driver_phone_number text not null check (driver_phone_number ~ '^\+?[0-9]{8,15}$'),
    primary key (delivery_id, driver_phone_number)
);

-- Food safety check (entity list #12 + UI screen "Food Safety Check")  [added to relational schema]
create table if not exists food_safety_check (
    check_id             bigint generated always as identity primary key,
    check_time           timestamptz not null default now(),
    temperature_c        numeric(5,2) check (temperature_c between -30 and 100),
    packaging_condition  text not null check (packaging_condition in ('good','acceptable','damaged')),
    food_condition       text not null check (food_condition in ('fresh','acceptable','unsafe')),
    compliance_status    text not null check (compliance_status in ('passed','failed')),
    checked_by           uuid references app_user(user_id) on delete set null,
    delivery_id          bigint not null references delivery(delivery_id) on delete cascade
);

-- ---------------------------------------------------------------------
-- 8. Notifications (alerts for waste spikes / expiry – FR 3)  [added]
-- ---------------------------------------------------------------------
create table if not exists notification (
    notification_id  bigint generated always as identity primary key,
    user_id          uuid references app_user(user_id) on delete cascade,
    branch_id        bigint references branch(branch_id) on delete cascade,
    type             text not null check (type in ('expiry','waste_spike','donation','delivery','system')),
    title            text not null,
    body             text,
    is_read          boolean not null default false,
    created_at       timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Indexes for dashboard queries (NFR 1)
-- ---------------------------------------------------------------------
create index if not exists idx_inventory_branch       on inventory(branch_id);
create index if not exists idx_inventory_expiry       on inventory(expiry_date);
create index if not exists idx_waste_inventory        on waste_record(inventory_id);
create index if not exists idx_waste_date             on waste_record(waste_date);
create index if not exists idx_donation_branch        on donation(branch_id);
create index if not exists idx_allocation_charity     on donation_allocation(charity_id);
create index if not exists idx_forecast_item_date     on demand_forecast(food_item_id, forecast_date);
create index if not exists idx_notification_user      on notification(user_id, is_read);
