-- 0012 Company set-up.
--
--   app.is_platform_staff   is the signed-in user one of our own team?
--   app.seed_company        the starter data every company begins with
--   public.create_company   makes a company, its starter data and its owner
--
-- A new company gets its own copy of the seven roles and their permissions,
-- the units, payment modes, expense categories, locations, shifts, settings,
-- two financial years and the number series. Everything can be edited in
-- Settings afterwards; nothing here is shared between companies.

-- Is the signed-in user an active member of the platform team?
create or replace function app.is_platform_staff(p_role text default null) returns boolean
language sql stable security definer set search_path = public, app as
$$
  select exists (
    select 1
    from platform_staff s
    join users u on u.id = s.user_id
    where s.user_id = auth.uid()
      and s.is_active and u.is_active
      and (p_role is null or s.staff_role = p_role))
$$;

-- ---------------------------------------------------------------------------
-- Starter data for one company
-- ---------------------------------------------------------------------------
-- p_first_fy_start is the 1 April the company's first financial year begins
-- on. Two years are created: that one and the next.
create or replace function app.seed_company(p_company uuid, p_first_fy_start date) returns void
language plpgsql security definer set search_path = public, app as
$$
begin
  if exists (select 1 from roles where company_id = p_company) then
    raise exception 'ALREADY_SET_UP: company % already has its starter data', p_company;
  end if;

  -- Every module is on. Editions will switch some off.
  insert into company_modules (company_id, module)
  select p_company, m
  from unnest(array[
    'masters_parties','masters_items','masters_employees','masters_other',
    'sales','receipts_payments','purchases','dispatch','stock','production',
    'attendance','payroll','expenses','maintenance','cash_bank','reports','admin']) as m;

  insert into roles (company_id, code, name) values
    (p_company, 'owner',      'Owner'),
    (p_company, 'accountant', 'Accountant'),
    (p_company, 'store',      'Store keeper'),
    (p_company, 'production', 'Production supervisor'),
    (p_company, 'hr',         'HR and timekeeper'),
    (p_company, 'sales',      'Sales and dispatch'),
    (p_company, 'viewer',     'Viewer (chartered accountant)');

  -- Role permissions. Columns: view, create, approve, cancel, own_only.
  -- Anything not listed is denied.
  insert into role_permissions
    (company_id, role_id, module, can_view, can_create, can_approve, can_cancel, own_only)
  select p_company, r.id, x.module, x.v, x.c, x.a, x.x, x.o
  from (values
    -- owner: everything
    ('owner','masters_parties',true,true,true,true,false),
    ('owner','masters_items',true,true,true,true,false),
    ('owner','masters_employees',true,true,true,true,false),
    ('owner','masters_other',true,true,true,true,false),
    ('owner','sales',true,true,true,true,false),
    ('owner','receipts_payments',true,true,true,true,false),
    ('owner','purchases',true,true,true,true,false),
    ('owner','dispatch',true,true,true,true,false),
    ('owner','stock',true,true,true,true,false),
    ('owner','production',true,true,true,true,false),
    ('owner','attendance',true,true,true,true,false),
    ('owner','payroll',true,true,true,true,false),
    ('owner','expenses',true,true,true,true,false),
    ('owner','maintenance',true,true,true,true,false),
    ('owner','cash_bank',true,true,true,true,false),
    ('owner','reports',true,true,true,true,false),
    ('owner','admin',true,true,true,true,false),
    -- accountant
    ('accountant','masters_parties',true,true,false,false,false),
    ('accountant','masters_items',true,true,false,false,false),
    ('accountant','masters_employees',true,true,false,false,false),
    ('accountant','masters_other',true,true,false,false,false),
    ('accountant','sales',true,true,false,false,false),
    ('accountant','receipts_payments',true,true,false,false,false),
    ('accountant','purchases',true,true,false,false,false),
    ('accountant','dispatch',true,true,false,false,false),
    ('accountant','stock',true,false,false,false,false),
    ('accountant','production',true,false,false,false,false),
    ('accountant','attendance',true,false,false,false,false),
    ('accountant','payroll',true,true,false,false,false),
    ('accountant','expenses',true,true,false,false,false),
    ('accountant','maintenance',true,false,false,false,false),
    ('accountant','cash_bank',true,true,false,false,false),
    ('accountant','reports',true,false,false,false,false),
    -- store keeper
    ('store','masters_parties',true,false,false,false,false),
    ('store','masters_items',true,true,false,false,false),
    ('store','masters_other',true,false,false,false,false),
    ('store','sales',true,false,false,false,false),
    ('store','purchases',true,true,false,false,false),
    ('store','dispatch',true,true,false,false,false),
    ('store','stock',true,true,false,false,false),
    ('store','production',true,false,false,false,false),
    ('store','expenses',true,true,false,false,true),
    ('store','maintenance',true,true,false,false,false),
    ('store','reports',true,false,false,false,false),
    -- production supervisor
    ('production','masters_items',true,false,false,false,false),
    ('production','masters_employees',true,false,false,false,false),
    ('production','masters_other',true,false,false,false,false),
    ('production','stock',true,false,false,false,false),
    ('production','production',true,true,false,false,false),
    ('production','attendance',true,true,false,false,false),
    ('production','expenses',true,true,false,false,true),
    ('production','maintenance',true,true,false,false,false),
    ('production','reports',true,false,false,false,false),
    -- hr and timekeeper
    ('hr','masters_employees',true,true,false,false,false),
    ('hr','masters_other',true,false,false,false,false),
    ('hr','attendance',true,true,false,false,false),
    ('hr','payroll',true,true,false,false,false),
    ('hr','expenses',true,true,false,false,true),
    ('hr','reports',true,false,false,false,false),
    -- sales and dispatch
    ('sales','masters_parties',true,true,false,false,false),
    ('sales','masters_items',true,false,false,false,false),
    ('sales','masters_other',true,false,false,false,false),
    ('sales','sales',true,true,false,false,false),
    ('sales','receipts_payments',true,false,false,false,false),
    ('sales','dispatch',true,true,false,false,false),
    ('sales','stock',true,false,false,false,false),
    ('sales','expenses',true,true,false,false,true),
    ('sales','reports',true,false,false,false,false),
    -- viewer: read-only, no attendance or payroll
    ('viewer','masters_parties',true,false,false,false,false),
    ('viewer','masters_items',true,false,false,false,false),
    ('viewer','masters_other',true,false,false,false,false),
    ('viewer','sales',true,false,false,false,false),
    ('viewer','receipts_payments',true,false,false,false,false),
    ('viewer','purchases',true,false,false,false,false),
    ('viewer','dispatch',true,false,false,false,false),
    ('viewer','stock',true,false,false,false,false),
    ('viewer','production',true,false,false,false,false),
    ('viewer','expenses',true,false,false,false,false),
    ('viewer','maintenance',true,false,false,false,false),
    ('viewer','cash_bank',true,false,false,false,false),
    ('viewer','reports',true,false,false,false,false)
  ) as x(role_code, module, v, c, a, x, o)
  join roles r on r.company_id = p_company and r.code = x.role_code;

  -- Lists carried over from the first client's workbook.
  insert into units (company_id, code, name, decimals) values
    (p_company, 'NOS', 'Nos',   0),
    (p_company, 'KG',  'Kg',    3),
    (p_company, 'MT',  'MT',    3),
    (p_company, 'SET', 'Set',   0),
    (p_company, 'PCS', 'Piece', 0),
    (p_company, 'LTR', 'Litre', 3),
    (p_company, 'HR',  'Hour',  2),
    (p_company, 'DAY', 'Day',   2);

  insert into unit_conversions (company_id, from_unit_id, to_unit_id, factor)
  select p_company, f.id, t.id, 1000
  from units f, units t
  where f.company_id = p_company and t.company_id = p_company
    and f.code = 'MT' and t.code = 'KG';

  insert into payment_modes (company_id, code, name, is_cash, needs_reference) values
    (p_company, 'cash',      'Cash',      true,  false),
    (p_company, 'bank',      'Bank',      false, true),
    (p_company, 'upi',       'UPI',       false, true),
    (p_company, 'cheque',    'Cheque',    false, true),
    (p_company, 'neft_rtgs', 'NEFT/RTGS', false, true),
    (p_company, 'other',     'Other',     false, false);

  insert into expense_categories (company_id, name)
  select p_company, n
  from unnest(array[
    'Electricity','Transport','Fuel','Packing','Office','Tea/Refreshment',
    'Telephone/Internet','Loading/Unloading','Maintenance','Other']) as n;

  -- Starter values: edit or replace these in Settings.
  insert into locations (company_id, code, name, type) values
    (p_company, 'RAW',      'Raw material store', 'raw_store'),
    (p_company, 'FLOOR',    'Shop floor',         'shop_floor'),
    (p_company, 'FINISHED', 'Finished goods',     'finished_store'),
    (p_company, 'REJECTED', 'Rejected',           'rejected');

  -- The timings are placeholders: shifts are set as needed, per employee and
  -- per day.
  insert into shifts (company_id, name, start_time, end_time, break_minutes, standard_hours) values
    (p_company, 'Day',     '08:00', '20:00', 60, 8),
    (p_company, 'Night',   '20:00', '08:00', 60, 8),
    (p_company, 'General', '09:00', '18:00', 60, 8);

  insert into rejection_reasons (company_id, name) values
    (p_company, 'Not specified');

  -- Settings: every limit and switch.
  insert into settings (company_id, key, value, description) values
    (p_company, 'round_invoice_total',          'true',   'Round the invoice total to the nearest rupee'),
    (p_company, 'backdate_days_limit',          '7',      'Days a document may be back-dated without the Owner'),
    (p_company, 'expense_approval_threshold',   '5000',   'An expense voucher above this amount needs approval'),
    (p_company, 'write_off_limit',              '10',     'Largest short payment a user may write off without the Owner'),
    (p_company, 'block_over_credit_limit',      'false',  'Block (true) or only warn (false) when a customer passes the credit limit'),
    (p_company, 'block_negative_cash',          'false',  'Block (true) or only warn (false) when a cash payment exceeds cash in hand'),
    (p_company, 'cash_receipt_limit',           '200000', 'Warn when cash from one party in a day reaches this amount'),
    (p_company, 'cash_expense_limit',           '10000',  'Warn when cash paid to one person in a day passes this amount'),
    (p_company, 'cash_expense_limit_transport', '35000',  'The same limit for goods transport payments'),
    (p_company, 'eway_bill_threshold',          '50000',  'Warn when a dispatch above this value has no e-way bill number'),
    (p_company, 'msme_max_credit_days',         '45',     'Longest due date allowed on a bill from a micro or small supplier'),
    (p_company, 'weekly_hours_limit',           '48',     'Warn when an employee passes these hours in a week'),
    (p_company, 'quarterly_ot_limit',           '144',    'Warn when an employee passes these overtime hours in a quarter'),
    (p_company, 'ot_multiplier',                '2',      'Overtime rate as a multiple of the hourly wage, when no rate is set'),
    (p_company, 'bom_variance_alert_pct',       '5',      'Flag a batch whose material use differs from its bill of materials by more than this'),
    (p_company, 'monthly_pay_divisor',          '"calendar"', 'Days used to work out a day''s pay for monthly staff: calendar, 26 or 30');

  -- Two financial years and their number series.
  insert into financial_years (company_id, label, short_label, start_date, end_date)
  select p_company,
         to_char(s, 'YYYY') || '-' || to_char(s + interval '1 year', 'YY'),
         to_char(s, 'YY')   || '-' || to_char(s + interval '1 year', 'YY'),
         s::date,
         (s + interval '1 year' - interval '1 day')::date
  from generate_series(p_first_fy_start::timestamp,
                       p_first_fy_start::timestamp + interval '1 year',
                       interval '1 year') as s;

  insert into number_series (company_id, doc_type, fy_id, prefix)
  select p_company, s.doc_type, fy.id, s.prefix
  from financial_years fy
  cross join (values
    ('opening',          'OPN'),
    ('gst_invoice',      'INV'),
    ('non_gst_invoice',  'BOS'),
    ('receipt',          'RCT'),
    ('dispatch',         'DC'),
    ('sales_return',     'CN'),
    ('purchase_bill',    'PUR'),
    ('supplier_payment', 'PAY'),
    ('purchase_return',  'DN'),
    ('production_batch', 'BAT'),
    ('stock_adjustment', 'ADJ'),
    ('expense',          'EXP'),
    ('maintenance_job',  'MNT'),
    ('transfer',         'TRF'),
    ('other_cash',       'OCE'),
    ('advance',          'ADV'),
    ('salary_payment',   'SAL')
  ) as s(doc_type, prefix)
  where fy.company_id = p_company;
end
$$;

-- ---------------------------------------------------------------------------
-- create_company
-- ---------------------------------------------------------------------------
-- Makes a company with its starter data. Only our own team (a platform admin)
-- or the service role may call it; a client's own users never can.
--   p_owner_user_id    the person who becomes its Owner. Their row in users
--                      must exist already. Leave null to add the owner later.
--   p_first_fy_start   1 April of the first financial year; by default the
--                      year that contains today.
--   p_id               the new company's id. The caller may choose it, so that
--                      a repeated call cannot make a second company.
create or replace function public.create_company(
  p_legal_name      text,
  p_address_line1   text,
  p_city            text,
  p_state_code      text,
  p_pincode         text,
  p_gst_registered  boolean default true,
  p_gstin           text    default null,
  p_trade_name      text    default null,
  p_owner_user_id   uuid    default null,
  p_first_fy_start  date    default null,
  p_id              uuid    default gen_random_uuid()
) returns uuid
language plpgsql security definer set search_path = public, app as
$$
declare
  v_id    uuid := coalesce(p_id, gen_random_uuid());
  v_start date := p_first_fy_start;
  v_today date := app.today();
begin
  if app.uid() is not null and not app.is_platform_staff('admin') then
    raise exception 'NOT_ALLOWED: only the platform team can create a company'
      using errcode = '42501';
  end if;
  if p_owner_user_id is not null
     and not exists (select 1 from users where id = p_owner_user_id and is_active) then
    raise exception 'NOT_FOUND: user %', p_owner_user_id;
  end if;
  if v_start is null then
    v_start := make_date(
      extract(year from v_today)::integer - case when extract(month from v_today) < 4 then 1 else 0 end,
      4, 1);
  end if;

  insert into companies (id, status, legal_name, trade_name, address_line1, city,
                         state_code, pincode, gst_registered, gstin)
  values (v_id, 'trial', btrim(p_legal_name), nullif(btrim(p_trade_name), ''),
          btrim(p_address_line1), btrim(p_city), p_state_code, p_pincode,
          p_gst_registered, nullif(upper(btrim(p_gstin)), ''));

  perform app.seed_company(v_id, v_start);

  if p_owner_user_id is not null then
    insert into company_members (company_id, user_id, role_id)
    select v_id, p_owner_user_id, r.id
    from roles r
    where r.company_id = v_id and r.code = 'owner';
  end if;

  -- The audit trigger on companies has already recorded the new row.
  return v_id;
end
$$;

-- Functions are executable by everyone unless told otherwise, so say it.
revoke execute on function app.seed_company(uuid, date) from public, anon, authenticated;
grant  execute on function app.seed_company(uuid, date) to service_role;

revoke execute on function app.is_platform_staff(text) from public, anon;
grant  execute on function app.is_platform_staff(text) to authenticated, service_role;

revoke execute on function public.create_company(
  text, text, text, text, text, boolean, text, text, uuid, date, uuid) from public, anon;
grant  execute on function public.create_company(
  text, text, text, text, text, boolean, text, text, uuid, date, uuid) to authenticated, service_role;

-- No table was added here, but end as every later migration should.
select app.self_check();
