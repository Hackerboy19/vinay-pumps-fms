-- 0002 Masters (17 tables)
-- Masters are never deleted once used: foreign keys default to RESTRICT.
-- Make a master inactive instead (is_active = false).

-- ---------------------------------------------------------------------------
-- 11. units
-- ---------------------------------------------------------------------------
create table public.units (
  id       uuid primary key default gen_random_uuid(),
  code     text not null unique check (code ~ '^[A-Z]{2,5}$'),
  name     text not null unique,
  decimals smallint not null check (decimals in (0, 2, 3))   -- 0 = whole numbers only
);
select app.add_stamps('public.units');

-- ---------------------------------------------------------------------------
-- 12. locations
-- ---------------------------------------------------------------------------
create table public.locations (
  id        uuid primary key default gen_random_uuid(),
  code      text not null unique check (code ~ '^[A-Z0-9_]{2,12}$'),
  name      text not null unique,
  type      text not null check (type in ('raw_store','shop_floor','finished_store','rejected')),
  is_active boolean not null default true
);
select app.add_stamps('public.locations');

-- ---------------------------------------------------------------------------
-- 13. parties  (customers, suppliers, transporters, service providers)
-- ---------------------------------------------------------------------------
create table public.parties (
  id                  uuid primary key default gen_random_uuid(),
  code                text not null unique check (code ~ '^P[0-9]{4,6}$'),
  name                text not null check (btrim(name) <> ''),
  name_key            text generated always as (app.name_key(name)) stored,
  legal_name          text,
  is_customer         boolean not null default false,
  is_supplier         boolean not null default false,
  is_transporter      boolean not null default false,
  is_service_provider boolean not null default false,
  contact_person      text,
  phone               text check (phone ~ '^\+91[6-9][0-9]{9}$'),
  alt_phone           text check (alt_phone ~ '^\+91[6-9][0-9]{9}$'),
  email               text check (email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  address_line1       text,
  address_line2       text,
  city                text,
  state_code          char(2) check (state_code ~ '^[0-9]{2}$'),
  pincode             text check (pincode ~ '^[1-9][0-9]{5}$'),
  gst_treatment       text not null default 'unregistered'
                      check (gst_treatment in ('registered','unregistered')),
  gstin               text,
  pan                 text check (pan ~ '^[A-Z]{5}[0-9]{4}[A-Z]$'),
  udyam_no            text check (udyam_no ~ '^UDYAM-[A-Z]{2}-[0-9]{2}-[0-9]{7}$'),
  msme_category       text not null default 'none'
                      check (msme_category in ('micro','small','medium','none')),
  credit_days         integer not null default 0 check (credit_days between 0 and 365),
  credit_limit        app.amount check (credit_limit >= 0),
  is_active           boolean not null default true,
  notes               text check (length(notes) <= 500),
  check (is_customer or is_supplier or is_transporter or is_service_provider),
  check (gstin is null or app.gstin_ok(gstin)),
  check ((gst_treatment = 'registered') = (gstin is not null)),
  check (gstin is null or state_code = left(gstin, 2)),
  check (gstin is null or pan is null or substr(gstin, 3, 10) = pan),
  check (not is_customer or state_code is not null)   -- needed for place of supply
);
create unique index parties_name_key_uq on public.parties (name_key);
create unique index parties_gstin_uq on public.parties (gstin) where gstin is not null;
create index parties_phone_idx on public.parties (phone);
select app.add_stamps('public.parties');

-- ---------------------------------------------------------------------------
-- 14. items  (raw materials, finished pumps, spares, consumables, scrap,
--             and charge items such as freight and packing)
-- ---------------------------------------------------------------------------
create table public.items (
  id              uuid primary key default gen_random_uuid(),
  code            text not null unique check (code ~ '^[A-Z]{2}-[0-9]{4,6}$'),
  name            text not null check (btrim(name) <> ''),
  name_key        text generated always as (app.name_key(name)) stored,
  item_type       text not null check (item_type in (
                    'raw_material','finished_good','semi_finished','consumable',
                    'spare','packing','scrap','charge')),
  unit_id         uuid not null references public.units(id),
  hsn_code        text check (hsn_code ~ '^([0-9]{4}|[0-9]{6}|[0-9]{8})$'),
  tax_category    text not null default 'taxable'
                  check (tax_category in ('taxable','exempt','nil_rated','non_gst')),
  gst_rate        app.pct not null default 0,
  sale_rate       app.rate check (sale_rate >= 0),
  purchase_rate   app.rate check (purchase_rate >= 0),
  reorder_level   app.qty check (reorder_level >= 0),
  is_stocked      boolean not null default true,      -- false: never enters the stock ledger
  is_serialized   boolean not null default false,
  warranty_months integer check (warranty_months between 0 and 120),
  is_active       boolean not null default true,
  check (tax_category = 'taxable' or gst_rate = 0),
  check (item_type <> 'charge' or not is_stocked),
  check (tax_category <> 'taxable' or hsn_code is not null)
);
create unique index items_name_key_uq on public.items (name_key);
select app.add_stamps('public.items');

-- ---------------------------------------------------------------------------
-- 15. unit_conversions  (1 MT = 1000 KG; item-specific pack sizes)
-- ---------------------------------------------------------------------------
create table public.unit_conversions (
  id           uuid primary key default gen_random_uuid(),
  item_id      uuid references public.items(id),          -- null = applies to all items
  from_unit_id uuid not null references public.units(id),
  to_unit_id   uuid not null references public.units(id),
  factor       numeric(18,6) not null check (factor > 0), -- 1 from_unit = factor to_units
  check (from_unit_id <> to_unit_id)
);
create unique index unit_conversions_global_uq
  on public.unit_conversions (from_unit_id, to_unit_id) where item_id is null;
create unique index unit_conversions_item_uq
  on public.unit_conversions (item_id, from_unit_id, to_unit_id) where item_id is not null;
select app.add_stamps('public.unit_conversions');

-- ---------------------------------------------------------------------------
-- 16. bom, 17. bom_lines  (bill of materials, versioned)
-- ---------------------------------------------------------------------------
create table public.bom (
  id         uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.items(id),
  version    integer not null check (version > 0),
  output_qty app.qty not null default 1 check (output_qty > 0),
  is_active  boolean not null default true,
  notes      text check (length(notes) <= 500),
  unique (product_id, version)
);
create unique index bom_one_active_uq on public.bom (product_id) where is_active;
select app.add_stamps('public.bom');

create table public.bom_lines (
  id             uuid primary key default gen_random_uuid(),
  bom_id         uuid not null references public.bom(id) on delete cascade,
  component_id   uuid not null references public.items(id),
  qty_per_output app.qty not null check (qty_per_output > 0),
  unit_id        uuid not null references public.units(id),
  scrap_pct      app.pct not null default 0,
  unique (bom_id, component_id)
);
select app.add_stamps('public.bom_lines');

-- ---------------------------------------------------------------------------
-- 18. departments, 19. shifts
-- ---------------------------------------------------------------------------
create table public.departments (
  id        uuid primary key default gen_random_uuid(),
  name      text not null unique check (btrim(name) <> ''),
  is_active boolean not null default true
);
select app.add_stamps('public.departments');

-- Shift timings are editable. An employee has a default shift, and the shift
-- can be changed on any attendance row or production batch.
create table public.shifts (
  id               uuid primary key default gen_random_uuid(),
  name             text not null unique check (btrim(name) <> ''),
  start_time       time not null,
  end_time         time not null,
  break_minutes    integer not null default 0 check (break_minutes between 0 and 240),
  standard_hours   numeric(4,2) not null check (standard_hours > 0 and standard_hours <= 24),
  crosses_midnight boolean generated always as (end_time <= start_time) stored,
  is_active        boolean not null default true
);
select app.add_stamps('public.shifts');

-- ---------------------------------------------------------------------------
-- 20. employees, 21. employee_rates
-- ---------------------------------------------------------------------------
create table public.employees (
  id               uuid primary key default gen_random_uuid(),
  emp_code         text not null unique check (emp_code ~ '^E[0-9]{4,6}$'),
  name             text not null check (btrim(name) <> ''),
  phone            text check (phone ~ '^\+91[6-9][0-9]{9}$'),
  designation      text,
  department_id    uuid references public.departments(id),
  default_shift_id uuid references public.shifts(id),
  joined_on        date not null,
  left_on          date,
  bank_account_no  text,
  bank_ifsc        text check (bank_ifsc ~ '^[A-Z]{4}0[A-Z0-9]{6}$'),
  uan_no           text,
  esic_no          text,
  is_active        boolean not null default true,
  check (left_on is null or left_on >= joined_on)
);
select app.add_stamps('public.employees');

alter table public.company_members
  add constraint company_members_employee_fk foreign key (employee_id) references public.employees(id);

-- Pay rate history. The rate for a day is the row with the latest
-- effective_from on or before that day.
create table public.employee_rates (
  id             uuid primary key default gen_random_uuid(),
  employee_id    uuid not null references public.employees(id),
  effective_from date not null,
  pay_type       text not null check (pay_type in ('monthly','daily','piece_rate')),
  base_rate      app.amount not null check (base_rate >= 0),  -- per month or per day; 0 for piece rate
  ot_rate        app.amount check (ot_rate >= 0),             -- per hour; null = twice the hourly wage
  unique (employee_id, effective_from)
);
select app.add_stamps('public.employee_rates');

-- ---------------------------------------------------------------------------
-- 22. machines
-- ---------------------------------------------------------------------------
create table public.machines (
  id           uuid primary key default gen_random_uuid(),
  code         text not null unique check (code ~ '^M[0-9]{3,5}$'),
  name         text not null check (btrim(name) <> ''),
  make         text,
  model        text,
  serial_no    text,
  location_id  uuid references public.locations(id),
  purchased_on date,
  is_active    boolean not null default true
);
select app.add_stamps('public.machines');

-- ---------------------------------------------------------------------------
-- 23. accounts  (cash boxes and bank accounts)
-- ---------------------------------------------------------------------------
create table public.accounts (
  id            uuid primary key default gen_random_uuid(),
  name          text not null unique check (btrim(name) <> ''),
  type          text not null check (type in ('cash','bank','wallet')),
  bank_name     text,
  account_last4 text check (account_last4 ~ '^[0-9]{4}$'),
  ifsc          text check (ifsc ~ '^[A-Z]{4}0[A-Z0-9]{6}$'),
  is_active     boolean not null default true,
  check (type <> 'bank' or bank_name is not null)
);
select app.add_stamps('public.accounts');

-- ---------------------------------------------------------------------------
-- 24. expense_categories, 25. payment_modes, 26. holidays, 27. rejection_reasons
-- ---------------------------------------------------------------------------
create table public.expense_categories (
  id        uuid primary key default gen_random_uuid(),
  name      text not null check (btrim(name) <> ''),
  name_key  text generated always as (app.name_key(name)) stored unique,
  is_active boolean not null default true
);
select app.add_stamps('public.expense_categories');

create table public.payment_modes (
  id              uuid primary key default gen_random_uuid(),
  code            text not null unique check (code in ('cash','bank','upi','cheque','neft_rtgs','other')),
  name            text not null unique,
  is_cash         boolean not null default false,
  needs_reference boolean not null default false
);
select app.add_stamps('public.payment_modes');

create table public.holidays (
  id           uuid primary key default gen_random_uuid(),
  holiday_date date not null unique,
  name         text not null check (btrim(name) <> '')
);
select app.add_stamps('public.holidays');

create table public.rejection_reasons (
  id        uuid primary key default gen_random_uuid(),
  name      text not null unique check (btrim(name) <> ''),
  is_active boolean not null default true
);
select app.add_stamps('public.rejection_reasons');

-- ---------------------------------------------------------------------------
-- Role check: a party used on a document must hold the matching role.
-- Trigger arguments: column name, required flag column on parties.
-- ---------------------------------------------------------------------------
create or replace function app.check_party_role() returns trigger
language plpgsql security definer set search_path = public, app as
$$
declare
  v_col  text := tg_argv[0];
  v_flag text := tg_argv[1];
  v_id   uuid := (to_jsonb(new) ->> v_col)::uuid;
  v_ok   boolean;
begin
  if v_id is null then
    return new;
  end if;
  -- The party must belong to the document's own company.
  execute format('select %I from public.parties where id = $1 and company_id = $2', v_flag)
    into v_ok using v_id, new.company_id;
  if not coalesce(v_ok, false) then
    raise exception 'WRONG_PARTY_ROLE: %.% needs a party with % set', tg_table_name, v_col, v_flag;
  end if;
  return new;
end
$$;

create or replace function app.add_party_role_check(t regclass, col text, flag text) returns void
language plpgsql as
$$
begin
  execute format(
    'create trigger %I before insert or update of %I on %s
       for each row execute function app.check_party_role(%L, %L)',
    'trg_party_role_' || col, col, t, col, flag);
end
$$;
