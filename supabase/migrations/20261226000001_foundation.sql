-- Vinay Pumps Factory Management System
-- 0001 Foundation: helper schema, value types, shared functions,
--                  setup and control tables (10 tables).
--
-- Conventions used by every migration
--   * Money      app.amount  numeric(14,2)  rupees
--   * Quantity   app.qty     numeric(14,3)  always in the item's stock unit
--   * Rate       app.rate    numeric(14,4)
--   * Percent    app.pct     numeric(5,2)   0 to 100
--   * app.add_stamps(table)       adds created_at/by, updated_at/by
--   * app.add_doc_columns(table)  adds doc_no, doc_date, fy_id, status,
--                                 posted/cancelled stamps and version
--   * Lists of allowed values are CHECK constraints on text columns.

create schema if not exists app;

-- ---------------------------------------------------------------------------
-- Value types
-- ---------------------------------------------------------------------------
create domain app.amount as numeric(14,2);
create domain app.qty    as numeric(14,3);
create domain app.rate   as numeric(14,4);
create domain app.pct    as numeric(5,2) check (value between 0 and 100);

-- ---------------------------------------------------------------------------
-- Small shared functions
-- ---------------------------------------------------------------------------

-- The signed-in user's id (null for the service role and background jobs).
create or replace function app.uid() returns uuid
language sql stable as
$$ select auth.uid() $$;

-- Name comparison key: trimmed, single spaces, lower case.
create or replace function app.name_key(t text) returns text
language sql immutable as
$$ select lower(regexp_replace(btrim(t), '\s+', ' ', 'g')) $$;

-- GSTIN check: pattern plus the official check character (base-36, mod 36).
create or replace function app.gstin_ok(g text) returns boolean
language plpgsql immutable as
$$
declare
  chars constant text := '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  total integer := 0;
  v integer;
  p integer;
  i integer;
begin
  if g is null then
    return false;
  end if;
  if g !~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$' then
    return false;
  end if;
  for i in 1..14 loop
    v := position(substr(g, i, 1) in chars) - 1;
    p := v * (case when i % 2 = 1 then 1 else 2 end);
    total := total + (p / 36) + (p % 36);
  end loop;
  return substr(chars, ((36 - (total % 36)) % 36) + 1, 1) = substr(g, 15, 1);
end
$$;

-- Today's business date. Business dates are plain dates in Indian time;
-- the server clock's own time zone is never used for them.
create or replace function app.today() returns date
language sql stable as
$$ select (now() at time zone 'Asia/Kolkata')::date $$;

-- True while a posting or cancelling function is running in this transaction.
create or replace function app.is_posting() returns boolean
language sql stable as
$$ select coalesce(current_setting('app.posting', true), '') = 'on' $$;

-- ---------------------------------------------------------------------------
-- Table helpers
-- ---------------------------------------------------------------------------

-- Keeps updated_at / updated_by current on every UPDATE.
create or replace function app.touch() returns trigger
language plpgsql as
$$
begin
  new.updated_at := now();
  new.updated_by := coalesce(app.uid(), new.updated_by);
  return new;
end
$$;

-- Adds the four stamp columns and the touch trigger.
-- Call after public.users exists.
create or replace function app.add_stamps(t regclass) returns void
language plpgsql as
$$
begin
  execute format(
    'alter table %s
       add column created_at timestamptz not null default now(),
       add column created_by uuid default app.uid() references public.users(id),
       add column updated_at timestamptz not null default now(),
       add column updated_by uuid default app.uid() references public.users(id)', t);
  execute format(
    'create trigger trg_touch before update on %s
       for each row execute function app.touch()', t);
end
$$;

-- ---------------------------------------------------------------------------
-- 1. roles
-- ---------------------------------------------------------------------------
create table public.roles (
  id   uuid primary key default gen_random_uuid(),
  code text not null unique
       check (code in ('owner','accountant','store','production','hr','sales','viewer')),
  name text not null
);

-- ---------------------------------------------------------------------------
-- 2. users  (one row per Supabase auth user who may sign in)
-- ---------------------------------------------------------------------------
create table public.users (
  id          uuid primary key references auth.users(id) on delete restrict,
  full_name   text not null check (btrim(full_name) <> ''),
  phone       text check (phone ~ '^\+91[6-9][0-9]{9}$'),
  language    text not null default 'en' check (language in ('en','hi')),
  role_id     uuid not null references public.roles(id),
  employee_id uuid,                       -- FK to employees is added in 0002
  is_active   boolean not null default true
);

select app.add_stamps('public.roles');
select app.add_stamps('public.users');

-- ---------------------------------------------------------------------------
-- 3. role_permissions
-- ---------------------------------------------------------------------------
create table public.role_permissions (
  id          uuid primary key default gen_random_uuid(),
  role_id     uuid not null references public.roles(id) on delete cascade,
  module      text not null check (module in (
                'masters_parties','masters_items','masters_employees','masters_other',
                'sales','receipts_payments','purchases','dispatch','stock','production',
                'attendance','payroll','expenses','maintenance','cash_bank','reports','admin')),
  can_view    boolean not null default false,
  can_create  boolean not null default false,
  can_approve boolean not null default false,
  can_cancel  boolean not null default false,
  own_only    boolean not null default false,   -- sees and edits only own rows
  unique (role_id, module),
  check (can_view or not (can_create or can_approve or can_cancel))
);
select app.add_stamps('public.role_permissions');

-- Does the signed-in user hold this permission?
create or replace function app.can(p_module text, p_action text) returns boolean
language sql stable security definer set search_path = public, app as
$$
  select coalesce((
    select case p_action
             when 'view'    then rp.can_view
             when 'create'  then rp.can_create
             when 'approve' then rp.can_approve
             when 'cancel'  then rp.can_cancel
           end
    from users u
    join role_permissions rp on rp.role_id = u.role_id
    where u.id = auth.uid() and u.is_active and rp.module = p_module
  ), false)
$$;

-- True when the user's permission on the module is limited to own rows.
create or replace function app.own_only(p_module text) returns boolean
language sql stable security definer set search_path = public, app as
$$
  select coalesce((
    select rp.own_only
    from users u
    join role_permissions rp on rp.role_id = u.role_id
    where u.id = auth.uid() and u.is_active and rp.module = p_module
  ), true)
$$;

-- Is the caller a signed-in, active user? Used by read policies.
-- Security definer, so the check does not itself pass through the users policy.
create or replace function app.is_active_user() returns boolean
language sql stable security definer set search_path = public, app as
$$ select exists (select 1 from users u where u.id = auth.uid() and u.is_active) $$;

-- Raises unless the user holds the permission. Used inside posting functions.
-- The service role (no user id) is allowed, for imports and scheduled jobs.
create or replace function app.require(p_module text, p_action text) returns void
language plpgsql stable as
$$
begin
  if app.uid() is null then
    return;
  end if;
  if not app.can(p_module, p_action) then
    raise exception 'NOT_ALLOWED: % on %', p_action, p_module
      using errcode = '42501';
  end if;
end
$$;

-- ---------------------------------------------------------------------------
-- 4. company  (exactly one row)
-- ---------------------------------------------------------------------------
create table public.company (
  id              boolean primary key default true check (id),
  legal_name      text not null check (btrim(legal_name) <> ''),
  trade_name      text,
  address_line1   text not null,
  address_line2   text,
  city            text not null,
  state_code      char(2) not null check (state_code ~ '^[0-9]{2}$'),
  pincode         text not null check (pincode ~ '^[1-9][0-9]{5}$'),
  phone           text,
  email           text,
  pan             text check (pan ~ '^[A-Z]{5}[0-9]{4}[A-Z]$'),
  cin             text,
  gst_registered  boolean not null default true,
  gstin           text,
  udyam_no        text check (udyam_no ~ '^UDYAM-[A-Z]{2}-[0-9]{2}-[0-9]{7}$'),
  bank_name       text,
  bank_account_no text,
  bank_ifsc       text check (bank_ifsc ~ '^[A-Z]{4}0[A-Z0-9]{6}$'),
  invoice_terms   text,
  logo_path       text,
  check (gstin is null or app.gstin_ok(gstin)),
  check (not gst_registered or gstin is not null),
  check (gstin is null or left(gstin, 2) = state_code)
);
select app.add_stamps('public.company');

-- ---------------------------------------------------------------------------
-- 5. financial_years  (1 April to 31 March, never overlapping)
-- ---------------------------------------------------------------------------
create table public.financial_years (
  id          uuid primary key default gen_random_uuid(),
  label       text not null unique check (label ~ '^[0-9]{4}-[0-9]{2}$'),        -- 2026-27
  short_label text not null unique check (short_label ~ '^[0-9]{2}-[0-9]{2}$'),  -- 26-27
  start_date  date not null unique,
  end_date    date not null unique,
  is_closed   boolean not null default false,
  check (extract(month from start_date) = 4 and extract(day from start_date) = 1),
  check (end_date = (start_date + interval '1 year' - interval '1 day')::date),
  exclude using gist (daterange(start_date, end_date, '[]') with &&)
);
select app.add_stamps('public.financial_years');

-- The financial year a date falls in. Raises when none is set up.
create or replace function app.fy_for(d date) returns uuid
language plpgsql stable as
$$
declare
  v uuid;
begin
  select id into v from public.financial_years
  where d between start_date and end_date;
  if v is null then
    raise exception 'NO_FINANCIAL_YEAR: no financial year covers %', d;
  end if;
  return v;
end
$$;

-- ---------------------------------------------------------------------------
-- 6. period_locks  (a month that is closed to entry)
-- ---------------------------------------------------------------------------
create table public.period_locks (
  id        uuid primary key default gen_random_uuid(),
  fy_id     uuid not null references public.financial_years(id),
  month     date not null unique check (extract(day from month) = 1),
  locked_at timestamptz not null default now(),
  locked_by uuid references public.users(id)
);
select app.add_stamps('public.period_locks');

-- Raises when a business date cannot take entries.
create or replace function app.assert_period_open(d date) returns void
language plpgsql stable as
$$
declare
  fy public.financial_years;
begin
  select * into fy from public.financial_years where d between start_date and end_date;
  if not found then
    raise exception 'NO_FINANCIAL_YEAR: no financial year covers %', d;
  end if;
  if fy.is_closed then
    raise exception 'YEAR_CLOSED: financial year % is closed', fy.label;
  end if;
  if exists (select 1 from public.period_locks
             where month = date_trunc('month', d)::date) then
    raise exception 'PERIOD_LOCKED: % is in a locked month', d;
  end if;
end
$$;

-- The date rules every posting function applies to its document date:
-- not in the future, not back-dated beyond the limit (unless the user may
-- approve as admin), and in an open period.
create or replace function app.assert_doc_date(d date) returns void
language plpgsql stable as
$$
declare
  v_limit integer := coalesce(app.setting_num('backdate_days_limit'), 7)::integer;
begin
  if d > app.today() then
    raise exception 'FUTURE_DATE: % is after today', d;
  end if;
  if app.uid() is not null
     and d < app.today() - v_limit
     and not app.can('admin', 'approve') then
    raise exception 'BACKDATE_LIMIT: % is more than % days back; ask the Owner to post it', d, v_limit;
  end if;
  perform app.assert_period_open(d);
end
$$;

-- ---------------------------------------------------------------------------
-- 7. number_series  (next document number per type and year)
-- ---------------------------------------------------------------------------
create table public.number_series (
  id       uuid primary key default gen_random_uuid(),
  doc_type text not null check (doc_type in (
             'opening',
             'gst_invoice','non_gst_invoice','receipt','dispatch','sales_return',
             'purchase_bill','supplier_payment','purchase_return',
             'production_batch','stock_adjustment',
             'expense','maintenance_job','transfer','other_cash',
             'advance','salary_payment')),
  fy_id    uuid not null references public.financial_years(id),
  prefix   text not null check (prefix ~ '^[A-Z]{2,4}$'),
  next_no  integer not null default 1 check (next_no > 0),
  pad      integer not null default 4 check (pad between 3 and 6),
  unique (doc_type, fy_id),
  unique (prefix, fy_id)
);
select app.add_stamps('public.number_series');

-- Issues the next number for a document type, for the year of the given date.
-- Must be called inside the posting transaction: the series row stays locked
-- until commit, so two postings can never take the same number and a
-- rolled-back posting leaves no gap.
create or replace function app.next_doc_no(p_doc_type text, p_date date) returns text
language plpgsql security definer set search_path = public, app as
$$
declare
  s  number_series;
  fy financial_years;
  v  text;
begin
  select * into fy from financial_years where p_date between start_date and end_date;
  if not found then
    raise exception 'NO_FINANCIAL_YEAR: no financial year covers %', p_date;
  end if;
  select * into s from number_series
  where doc_type = p_doc_type and fy_id = fy.id
  for update;
  if not found then
    raise exception 'NO_NUMBER_SERIES: % for %', p_doc_type, fy.label;
  end if;
  v := s.prefix || '/' || fy.short_label || '/' || lpad(s.next_no::text, s.pad, '0');
  if length(v) > 16 then
    raise exception 'DOC_NO_TOO_LONG: % exceeds 16 characters', v;
  end if;
  update number_series set next_no = next_no + 1 where id = s.id;
  return v;
end
$$;

-- ---------------------------------------------------------------------------
-- 8. settings  (every limit and switch lives here, not in code)
-- ---------------------------------------------------------------------------
create table public.settings (
  key         text primary key check (key ~ '^[a-z][a-z0-9_]*$'),
  value       jsonb not null,
  description text not null
);
select app.add_stamps('public.settings');

create or replace function app.setting_num(k text) returns numeric
language sql stable as
$$ select (value #>> '{}')::numeric from public.settings where key = k $$;

create or replace function app.setting_bool(k text) returns boolean
language sql stable as
$$ select (value #>> '{}')::boolean from public.settings where key = k $$;

-- ---------------------------------------------------------------------------
-- 9. audit_log  (insert-only; written by triggers and posting functions)
-- ---------------------------------------------------------------------------
create table public.audit_log (
  id         bigint generated always as identity primary key,
  logged_at  timestamptz not null default clock_timestamp(),
  user_id    uuid references public.users(id),
  table_name text not null,
  row_id     text not null,
  action     text not null check (action in (
               'insert','update','delete','post','cancel','approve','reject',
               'lock','unlock','login','export','import')),
  old_values jsonb,
  new_values jsonb,
  reason     text
);
create index audit_log_row_idx on public.audit_log (table_name, row_id, logged_at);
create index audit_log_user_idx on public.audit_log (user_id, logged_at);

-- ---------------------------------------------------------------------------
-- 10. attachments
-- ---------------------------------------------------------------------------
create table public.attachments (
  id          uuid primary key default gen_random_uuid(),
  table_name  text not null,
  row_id      uuid not null,
  file_path   text not null unique,
  file_name   text not null,
  mime_type   text not null check (mime_type in ('image/jpeg','image/png','application/pdf')),
  size_bytes  integer not null check (size_bytes between 1 and 5242880),
  uploaded_at timestamptz not null default now(),
  uploaded_by uuid default app.uid() references public.users(id)
);
create index attachments_row_idx on public.attachments (table_name, row_id);

-- ---------------------------------------------------------------------------
-- Document helper (used by every document table in later migrations)
-- ---------------------------------------------------------------------------

-- Fills fy_id from doc_date.
-- Guard triggers are security definer: they must see the rows they check
-- whatever the caller's own read rights are.
create or replace function app.set_fy() returns trigger
language plpgsql security definer set search_path = public, app as
$$
begin
  new.fy_id := app.fy_for(new.doc_date);
  return new;
end
$$;

-- Guards a document header:
--   * a posted or cancelled document cannot be changed or deleted directly
--   * status can leave 'draft' only inside a posting function
--   * version rises by one on every change (optimistic locking: the client
--     updates "where id = :id and version = :version_read")
create or replace function app.guard_document() returns trigger
language plpgsql as
$$
begin
  if tg_op = 'DELETE' then
    if old.status <> 'draft' then
      raise exception 'DOC_LOCKED: % % is % and cannot be deleted',
        tg_table_name, old.doc_no, old.status;
    end if;
    return old;
  end if;
  if tg_op = 'INSERT' then
    if new.status <> 'draft' and not app.is_posting() then
      raise exception 'USE_POST_FUNCTION: % must be created as a draft', tg_table_name;
    end if;
    return new;
  end if;
  if not app.is_posting() then
    if old.status <> 'draft' then
      raise exception 'DOC_LOCKED: % % is % and cannot be edited',
        tg_table_name, old.doc_no, old.status;
    end if;
    if new.status <> 'draft' then
      raise exception 'USE_POST_FUNCTION: % can only be posted or cancelled by its function',
        tg_table_name;
    end if;
  end if;
  new.version := old.version + 1;
  return new;
end
$$;

-- Guards document lines: they can change only while the header is a draft.
-- Trigger arguments: parent table, foreign-key column on the line table.
create or replace function app.guard_document_line() returns trigger
language plpgsql security definer set search_path = public, app as
$$
declare
  v_parent text := tg_argv[0];
  v_fk     text := tg_argv[1];
  v_id     uuid;
  v_status text;
begin
  if app.is_posting() then
    return coalesce(new, old);
  end if;
  if tg_op = 'DELETE' then
    v_id := (to_jsonb(old) ->> v_fk)::uuid;
  else
    v_id := (to_jsonb(new) ->> v_fk)::uuid;
  end if;
  execute format('select status from public.%I where id = $1', v_parent)
    into v_status using v_id;
  if v_status is null then
    -- header already deleted in this statement (cascade)
    return coalesce(new, old);
  end if;
  if v_status <> 'draft' then
    raise exception 'DOC_LOCKED: lines of a % % cannot be changed', v_status, v_parent;
  end if;
  return coalesce(new, old);
end
$$;

-- Adds the standard document columns, checks, index and guard triggers.
create or replace function app.add_doc_columns(t regclass) returns void
language plpgsql as
$$
begin
  execute format(
    'alter table %s
       add column doc_no        text,
       add column doc_date      date not null,
       add column fy_id         uuid not null references public.financial_years(id),
       add column status        text not null default ''draft''
                                check (status in (''draft'',''posted'',''cancelled'')),
       add column posted_at     timestamptz,
       add column posted_by     uuid references public.users(id),
       add column cancelled_at  timestamptz,
       add column cancelled_by  uuid references public.users(id),
       add column cancel_reason text,
       add column version       integer not null default 1 check (version > 0),
       add check ((status = ''draft'') = (doc_no is null)),
       add check (doc_no is null or (length(doc_no) <= 16 and doc_no ~ ''^[A-Z0-9/-]+$'')),
       add check (status = ''draft'' or posted_at is not null),
       add check ((status = ''cancelled'') = (cancelled_at is not null)),
       add check (status <> ''cancelled'' or btrim(coalesce(cancel_reason, '''')) <> '''')', t);
  execute format(
    'create unique index on %s (fy_id, doc_no) where doc_no is not null', t);
  execute format(
    'create index on %s (doc_date)', t);
  execute format(
    'create trigger trg_set_fy before insert or update of doc_date on %s
       for each row execute function app.set_fy()', t);
  execute format(
    'create trigger trg_guard_doc before insert or update or delete on %s
       for each row execute function app.guard_document()', t);
end
$$;

-- Attaches the line guard to a line table.
create or replace function app.add_line_guard(t regclass, parent text, fk text) returns void
language plpgsql as
$$
begin
  execute format(
    'create trigger trg_guard_line before insert or update or delete on %s
       for each row execute function app.guard_document_line(%L, %L)', t, parent, fk);
end
$$;
