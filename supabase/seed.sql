-- Seed data: the fixed lists the system needs before the first user signs in.
-- Safe to run once on an empty database. It holds no customer, supplier,
-- employee, item or price: those come from the factory's own lists.

-- ---------------------------------------------------------------------------
-- Roles
-- ---------------------------------------------------------------------------
insert into public.roles (code, name) values
  ('owner',      'Owner'),
  ('accountant', 'Accountant'),
  ('store',      'Store keeper'),
  ('production', 'Production supervisor'),
  ('hr',         'HR and timekeeper'),
  ('sales',      'Sales and dispatch'),
  ('viewer',     'Viewer (chartered accountant)');

-- ---------------------------------------------------------------------------
-- Role permissions. Columns: view, create, approve, cancel, own_only.
-- Anything not listed is denied.
-- ---------------------------------------------------------------------------
insert into public.role_permissions (role_id, module, can_view, can_create, can_approve, can_cancel, own_only)
select r.id, x.module, x.v, x.c, x.a, x.x, x.o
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
join public.roles r on r.code = x.role_code;

-- ---------------------------------------------------------------------------
-- Lists carried over from the workbook's Masters sheet
-- ---------------------------------------------------------------------------
insert into public.units (code, name, decimals) values
  ('NOS', 'Nos',   0),
  ('KG',  'Kg',    3),
  ('MT',  'MT',    3),
  ('SET', 'Set',   0),
  ('PCS', 'Piece', 0),
  ('LTR', 'Litre', 3),
  ('HR',  'Hour',  2),
  ('DAY', 'Day',   2);

insert into public.unit_conversions (from_unit_id, to_unit_id, factor)
select f.id, t.id, 1000
from public.units f, public.units t
where f.code = 'MT' and t.code = 'KG';

insert into public.payment_modes (code, name, is_cash, needs_reference) values
  ('cash',      'Cash',      true,  false),
  ('bank',      'Bank',      false, true),
  ('upi',       'UPI',       false, true),
  ('cheque',    'Cheque',    false, true),
  ('neft_rtgs', 'NEFT/RTGS', false, true),
  ('other',     'Other',     false, false);

insert into public.expense_categories (name) values
  ('Electricity'), ('Transport'), ('Fuel'), ('Packing'), ('Office'),
  ('Tea/Refreshment'), ('Telephone/Internet'), ('Loading/Unloading'),
  ('Maintenance'), ('Other');

-- ---------------------------------------------------------------------------
-- Starter values: edit or replace these in Settings.
-- ---------------------------------------------------------------------------
insert into public.locations (code, name, type) values
  ('RAW',      'Raw material store', 'raw_store'),
  ('FLOOR',    'Shop floor',         'shop_floor'),
  ('FINISHED', 'Finished goods',     'finished_store'),
  ('REJECTED', 'Rejected',           'rejected');

-- Shift names come from the workbook's dropdown. The timings are placeholders:
-- shifts are set as needed, per employee and per day.
insert into public.shifts (name, start_time, end_time, break_minutes, standard_hours) values
  ('Day',     '08:00', '20:00', 60, 8),
  ('Night',   '20:00', '08:00', 60, 8),
  ('General', '09:00', '18:00', 60, 8);

insert into public.rejection_reasons (name) values
  ('Not specified');

-- ---------------------------------------------------------------------------
-- Settings: every limit and switch
-- ---------------------------------------------------------------------------
insert into public.settings (key, value, description) values
  ('round_invoice_total',          'true',   'Round the invoice total to the nearest rupee'),
  ('backdate_days_limit',          '7',      'Days a document may be back-dated without the Owner'),
  ('expense_approval_threshold',   '5000',   'An expense voucher above this amount needs approval'),
  ('write_off_limit',              '10',     'Largest short payment a user may write off without the Owner'),
  ('block_over_credit_limit',      'false',  'Block (true) or only warn (false) when a customer passes the credit limit'),
  ('block_negative_cash',          'false',  'Block (true) or only warn (false) when a cash payment exceeds cash in hand'),
  ('cash_receipt_limit',           '200000', 'Warn when cash from one party in a day reaches this amount'),
  ('cash_expense_limit',           '10000',  'Warn when cash paid to one person in a day passes this amount'),
  ('cash_expense_limit_transport', '35000',  'The same limit for goods transport payments'),
  ('eway_bill_threshold',          '50000',  'Warn when a dispatch above this value has no e-way bill number'),
  ('msme_max_credit_days',         '45',     'Longest due date allowed on a bill from a micro or small supplier'),
  ('weekly_hours_limit',           '48',     'Warn when an employee passes these hours in a week'),
  ('quarterly_ot_limit',           '144',    'Warn when an employee passes these overtime hours in a quarter'),
  ('ot_multiplier',                '2',      'Overtime rate as a multiple of the hourly wage, when no rate is set'),
  ('bom_variance_alert_pct',       '5',      'Flag a batch whose material use differs from its bill of materials by more than this'),
  ('monthly_pay_divisor',          '"calendar"', 'Days used to work out a day''s pay for monthly staff: calendar, 26 or 30');

-- ---------------------------------------------------------------------------
-- Financial years and number series
-- ---------------------------------------------------------------------------
insert into public.financial_years (label, short_label, start_date, end_date) values
  ('2026-27', '26-27', '2026-04-01', '2027-03-31'),
  ('2027-28', '27-28', '2027-04-01', '2028-03-31');

insert into public.number_series (doc_type, fy_id, prefix)
select s.doc_type, fy.id, s.prefix
from public.financial_years fy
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
) as s(doc_type, prefix);
