-- Smoke test for the schema, the guards and the reference posting functions.
-- Run by tests/local/run.sh on a freshly migrated and seeded scratch database.
-- Every check raises on failure; reaching the last line means all passed.

\set ON_ERROR_STOP on
set client_min_messages = warning;

-- Runs a statement that must fail with an error containing p_expect.
create or replace function pg_temp.must_fail(p_sql text, p_expect text) returns void
language plpgsql as
$$
begin
  begin
    execute p_sql;
  exception when others then
    if position(p_expect in sqlerrm) = 0 then
      raise exception 'expected an error containing "%", got: %', p_expect, sqlerrm;
    end if;
    return;
  end;
  raise exception 'expected an error containing "%", but the statement succeeded: %', p_expect, p_sql;
end
$$;

-- ---------------------------------------------------------------------------
-- 1. Shape of the schema
-- ---------------------------------------------------------------------------
do $$
declare n integer;
begin
  select count(*) into n from pg_tables where schemaname = 'public';
  assert n = 63, format('expected 63 tables, found %s', n);
end $$;

-- ---------------------------------------------------------------------------
-- 2. GSTIN check character, against three published GSTINs
-- ---------------------------------------------------------------------------
do $$
begin
  assert app.gstin_ok('24AFSPA5947B1ZL');
  assert app.gstin_ok('09AABCV7220M2Z0');
  assert app.gstin_ok('24AAACJ4887H1ZE');
  assert not app.gstin_ok('24AAACJ4887H1ZF');   -- wrong check character
  assert not app.gstin_ok('24aaacj4887h1ze');   -- lower case
  assert not app.gstin_ok('24AAACJ4887H1Z');    -- too short
end $$;

-- ---------------------------------------------------------------------------
-- 3. Test fixtures
-- ---------------------------------------------------------------------------
-- Builds a valid GSTIN from its first 14 characters.
create or replace function pg_temp.make_gstin(p14 text) returns text
language sql as
$$
  select p14 || c
  from regexp_split_to_table('0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ', '') as c
  where app.gstin_ok(p14 || c)
$$;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000001', 'owner@test.local'),
  ('00000000-0000-0000-0000-000000000002', 'sales@test.local');

insert into public.users (id, full_name, role_id)
select '00000000-0000-0000-0000-000000000001', 'Test Owner', id from public.roles where code = 'owner';
insert into public.users (id, full_name, role_id)
select '00000000-0000-0000-0000-000000000002', 'Test Sales', id from public.roles where code = 'sales';

-- act as the owner
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', false);

insert into public.company (legal_name, address_line1, city, state_code, pincode, pan, gst_registered, gstin)
values ('Test Pumps Private Limited', 'Industrial Area', 'Jaipur', '08', '302012',
        'AAACT1234A', true, pg_temp.make_gstin('08AAACT1234A1Z'));

insert into public.parties (id, code, name, is_customer, state_code, gst_treatment, gstin, pan, credit_days)
values
  ('10000000-0000-0000-0000-000000000001', 'P0001', 'Jaipur Dealer', true, '08', 'registered',
   pg_temp.make_gstin('08AAACJ1111A1Z'), 'AAACJ1111A', 30),
  ('10000000-0000-0000-0000-000000000002', 'P0002', 'Gujarat Dealer', true, '24', 'registered',
   pg_temp.make_gstin('24AAACG2222B1Z'), 'AAACG2222B', 0);
insert into public.parties (id, code, name, is_customer, is_supplier, state_code)
values ('10000000-0000-0000-0000-000000000003', 'P0003', 'Local Supplier', false, true, '08');

insert into public.items (id, code, name, item_type, unit_id, hsn_code, tax_category, gst_rate, is_stocked)
select '20000000-0000-0000-0000-000000000001', 'FG-0001', 'Submersible Pump 1 HP', 'finished_good',
       id, '8413', 'taxable', 18, true from public.units where code = 'NOS';
insert into public.items (id, code, name, item_type, unit_id, hsn_code, tax_category, gst_rate, is_stocked)
select '20000000-0000-0000-0000-000000000002', 'CH-0001', 'Freight', 'charge',
       id, '9965', 'taxable', 18, false from public.units where code = 'NOS';

-- ---------------------------------------------------------------------------
-- 4. Post a GST bill inside the state: CGST + SGST, rounding, numbering
--    2 pumps at 12,450.50 less 500 discount, plus freight 850
-- ---------------------------------------------------------------------------
insert into public.sales_invoices (id, bill_type, customer_id, doc_date)
values ('30000000-0000-0000-0000-000000000001', 'gst',
        '10000000-0000-0000-0000-000000000001', '2026-12-10');

insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate, discount)
select '30000000-0000-0000-0000-000000000001', 1, '20000000-0000-0000-0000-000000000001',
       2, id, 12450.50, 500 from public.units where code = 'NOS';
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select '30000000-0000-0000-0000-000000000001', 2, '20000000-0000-0000-0000-000000000002',
       1, id, 850 from public.units where code = 'NOS';

do $$
declare
  v_no text;
  i    public.sales_invoices;
  bal  numeric;
begin
  v_no := public.post_sales_invoice('30000000-0000-0000-0000-000000000001');
  assert v_no = 'INV/26-27/0001', v_no;
  select * into i from public.sales_invoices where id = '30000000-0000-0000-0000-000000000001';
  assert i.status = 'posted';
  assert i.taxable_total = 25251.00, i.taxable_total::text;
  assert i.cgst_total = 2272.59, i.cgst_total::text;
  assert i.sgst_total = 2272.59, i.sgst_total::text;
  assert i.igst_total = 0;
  assert i.round_off = -0.18, i.round_off::text;
  assert i.grand_total = 29796.00, i.grand_total::text;
  assert i.due_date = date '2027-01-09', i.due_date::text;   -- 30 credit days
  assert i.bill_to_name = 'Jaipur Dealer';
  assert not i.is_interstate;
  select balance into bal from public.v_party_balances
  where party_id = '10000000-0000-0000-0000-000000000001';
  assert bal = 29796.00, bal::text;
end $$;

-- ---------------------------------------------------------------------------
-- 5. A posted document and the ledgers cannot be changed
-- ---------------------------------------------------------------------------
select pg_temp.must_fail(
  $q$update public.sales_invoices set remarks = 'x' where id = '30000000-0000-0000-0000-000000000001'$q$,
  'DOC_LOCKED');
select pg_temp.must_fail(
  $q$delete from public.sales_invoices where id = '30000000-0000-0000-0000-000000000001'$q$,
  'DOC_LOCKED');
select pg_temp.must_fail(
  $q$update public.sales_invoice_lines set qty = 3 where invoice_id = '30000000-0000-0000-0000-000000000001'$q$,
  'DOC_LOCKED');
select pg_temp.must_fail(
  $q$update public.party_ledger set debit = 1$q$, 'APPEND_ONLY');
select pg_temp.must_fail(
  $q$delete from public.party_ledger$q$, 'APPEND_ONLY');
select pg_temp.must_fail(
  $q$insert into public.party_ledger (txn_date, party_id, debit, txn_type, source_table, source_id)
     values ('2026-12-10', '10000000-0000-0000-0000-000000000001', 5, 'invoice', 'x', gen_random_uuid())$q$,
  'USE_POST_FUNCTION');
select pg_temp.must_fail(
  $q$update public.audit_log set reason = 'x'$q$, 'APPEND_ONLY');
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('30000000-0000-0000-0000-000000000001')$q$, 'NOT_DRAFT');

-- ---------------------------------------------------------------------------
-- 6. GST bill to another state: IGST only
-- ---------------------------------------------------------------------------
insert into public.sales_invoices (id, bill_type, customer_id, doc_date)
values ('30000000-0000-0000-0000-000000000002', 'gst',
        '10000000-0000-0000-0000-000000000002', '2026-12-11');
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select '30000000-0000-0000-0000-000000000002', 1, '20000000-0000-0000-0000-000000000001',
       3, id, 9999.99 from public.units where code = 'NOS';

do $$
declare
  v_no text;
  i    public.sales_invoices;
begin
  v_no := public.post_sales_invoice('30000000-0000-0000-0000-000000000002');
  assert v_no = 'INV/26-27/0002', v_no;
  select * into i from public.sales_invoices where id = '30000000-0000-0000-0000-000000000002';
  assert i.is_interstate;
  assert i.place_of_supply = '24';
  assert i.taxable_total = 29999.97, i.taxable_total::text;
  assert i.cgst_total = 0 and i.sgst_total = 0;
  assert i.igst_total = 5399.99, i.igst_total::text;      -- 29999.97 x 18% = 5399.9946
  assert i.round_off = 0.04, i.round_off::text;           -- 35399.96 -> 35400
  assert i.grand_total = 35400.00, i.grand_total::text;
  assert i.due_date = date '2026-12-11';                  -- 0 credit days
end $$;

-- ---------------------------------------------------------------------------
-- 7. Non-GST bill: a taxable item needs a reason; no tax; its own series
-- ---------------------------------------------------------------------------
insert into public.sales_invoices (id, bill_type, customer_id, doc_date)
values ('30000000-0000-0000-0000-000000000003', 'non_gst',
        '10000000-0000-0000-0000-000000000001', '2026-12-12');
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select '30000000-0000-0000-0000-000000000003', 1, '20000000-0000-0000-0000-000000000001',
       1, id, 11000 from public.units where code = 'NOS';

select pg_temp.must_fail(
  $q$select public.post_sales_invoice('30000000-0000-0000-0000-000000000003')$q$,
  'NON_GST_REASON_REQUIRED');
-- a draft cannot be marked posted by a plain update
select pg_temp.must_fail(
  $q$update public.sales_invoices set status = 'posted', doc_no = 'INV/26-27/9999', posted_at = now()
     where id = '30000000-0000-0000-0000-000000000003'$q$,
  'USE_POST_FUNCTION');

update public.sales_invoices set non_gst_reason = 'Test reason'
where id = '30000000-0000-0000-0000-000000000003';

do $$
declare
  v_no text;
  i    public.sales_invoices;
  n    integer;
begin
  v_no := public.post_sales_invoice('30000000-0000-0000-0000-000000000003');
  assert v_no = 'BOS/26-27/0001', v_no;
  select * into i from public.sales_invoices where id = '30000000-0000-0000-0000-000000000003';
  assert i.cgst_total = 0 and i.sgst_total = 0 and i.igst_total = 0;
  assert i.grand_total = 11000.00;
  select count(*) into n from public.v_non_gst_register where has_taxable_item;
  assert n = 1;
  select count(*) into n from public.v_gst_sales_register;
  assert n = 3, n::text;         -- two lines of bill 1, one line of bill 2; the non-GST bill is absent
end $$;

-- ---------------------------------------------------------------------------
-- 8. Whole-number units, missing lines
-- ---------------------------------------------------------------------------
insert into public.sales_invoices (id, bill_type, customer_id, doc_date)
values ('30000000-0000-0000-0000-000000000004', 'gst',
        '10000000-0000-0000-0000-000000000001', '2026-12-12');
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('30000000-0000-0000-0000-000000000004')$q$, 'NO_LINES');
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select '30000000-0000-0000-0000-000000000004', 1, '20000000-0000-0000-0000-000000000001',
       0.5, id, 10000 from public.units where code = 'NOS';
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('30000000-0000-0000-0000-000000000004')$q$, 'QTY_DECIMALS');
-- a draft can be deleted, and its lines go with it
delete from public.sales_invoices where id = '30000000-0000-0000-0000-000000000004';

-- ---------------------------------------------------------------------------
-- 9. Cancel by reversal: number kept, ledger nets to zero, next number moves on
-- ---------------------------------------------------------------------------
select pg_temp.must_fail(
  $q$select public.cancel_sales_invoice('30000000-0000-0000-0000-000000000002', '  ')$q$,
  'REASON_REQUIRED');

do $$
declare
  i   public.sales_invoices;
  bal numeric;
  n   integer;
begin
  perform public.cancel_sales_invoice('30000000-0000-0000-0000-000000000002', 'Wrong customer');
  select * into i from public.sales_invoices where id = '30000000-0000-0000-0000-000000000002';
  assert i.status = 'cancelled' and i.doc_no = 'INV/26-27/0002';
  select balance into bal from public.v_party_balances
  where party_id = '10000000-0000-0000-0000-000000000002';
  assert bal = 0, bal::text;
  select count(*) into n from public.party_ledger
  where source_id = '30000000-0000-0000-0000-000000000002';
  assert n = 2;                                      -- original and reversal both remain
  select count(*) into n from public.v_gst_sales_register;
  assert n = 2, n::text;                             -- the cancelled bill leaves the register
end $$;

select pg_temp.must_fail(
  $q$select public.cancel_sales_invoice('30000000-0000-0000-0000-000000000002', 'again')$q$,
  'NOT_POSTED');

-- ---------------------------------------------------------------------------
-- 10. A locked month takes no entries
-- ---------------------------------------------------------------------------
insert into public.period_locks (fy_id, month)
select id, date '2026-11-01' from public.financial_years where label = '2026-27';

insert into public.sales_invoices (id, bill_type, customer_id, doc_date)
values ('30000000-0000-0000-0000-000000000005', 'gst',
        '10000000-0000-0000-0000-000000000001', '2026-11-28');
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select '30000000-0000-0000-0000-000000000005', 1, '20000000-0000-0000-0000-000000000001',
       1, id, 10000 from public.units where code = 'NOS';
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('30000000-0000-0000-0000-000000000005')$q$, 'PERIOD_LOCKED');
select pg_temp.must_fail(
  $q$insert into public.sales_invoices (bill_type, customer_id, doc_date)
     values ('gst', '10000000-0000-0000-0000-000000000001', '2025-06-01')$q$,
  'NO_FINANCIAL_YEAR');

-- ---------------------------------------------------------------------------
-- 11. Master and document rules held by the database
-- ---------------------------------------------------------------------------
-- a supplier cannot be billed as a customer
select pg_temp.must_fail(
  $q$insert into public.sales_invoices (bill_type, customer_id, doc_date)
     values ('gst', '10000000-0000-0000-0000-000000000003', '2026-12-12')$q$,
  'WRONG_PARTY_ROLE');
-- the same name with different spacing or case is the same party
select pg_temp.must_fail(
  $q$insert into public.parties (code, name, is_customer, state_code)
     values ('P0009', '  jaipur   DEALER ', true, '08')$q$,
  'parties_name_key_uq');
-- a master in use cannot be deleted
select pg_temp.must_fail(
  $q$delete from public.parties where id = '10000000-0000-0000-0000-000000000001'$q$,
  'violates foreign key');
-- the same supplier bill cannot be entered twice
insert into public.purchase_bills (supplier_id, supplier_bill_no, doc_date)
values ('10000000-0000-0000-0000-000000000003', 'A/101', '2026-12-05');
select pg_temp.must_fail(
  $q$insert into public.purchase_bills (supplier_id, supplier_bill_no, doc_date)
     values ('10000000-0000-0000-0000-000000000003', ' a/101 ', '2026-12-06')$q$,
  'purchase_bills_supplier_bill_uq');
-- a transfer needs two different accounts
insert into public.accounts (id, name, type) values
  ('40000000-0000-0000-0000-000000000001', 'Cash in hand', 'cash');
select pg_temp.must_fail(
  $q$insert into public.account_transfers (from_account_id, to_account_id, amount, doc_date)
     values ('40000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-000000000001', 100, '2026-12-05')$q$,
  'check');
-- discount above the line amount, zero quantity
select pg_temp.must_fail(
  $q$insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate, discount)
     select '30000000-0000-0000-0000-000000000005', 2, '20000000-0000-0000-0000-000000000001',
            1, id, 100, 150 from public.units where code = 'NOS'$q$,
  'check');
select pg_temp.must_fail(
  $q$insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
     select '30000000-0000-0000-0000-000000000005', 2, '20000000-0000-0000-0000-000000000001',
            0, id, 100 from public.units where code = 'NOS'$q$,
  'check');

-- one attendance row per employee per day
insert into public.employees (id, emp_code, name, joined_on)
values ('50000000-0000-0000-0000-000000000001', 'E0001', 'Test Worker', '2026-04-01');
insert into public.attendance (employee_id, att_date, status)
values ('50000000-0000-0000-0000-000000000001', '2026-12-01', 'present');
select pg_temp.must_fail(
  $q$insert into public.attendance (employee_id, att_date, status)
     values ('50000000-0000-0000-0000-000000000001', '2026-12-01', 'absent')$q$,
  'attendance_employee_id_att_date_key');

-- ---------------------------------------------------------------------------
-- 12. Audit trail and health check
-- ---------------------------------------------------------------------------
do $$
declare n integer;
begin
  select count(*) into n from public.audit_log
  where table_name = 'sales_invoices' and action = 'post';
  assert n = 3, n::text;
  select count(*) into n from public.audit_log
  where table_name = 'sales_invoices' and action = 'cancel' and reason = 'Wrong customer';
  assert n = 1;
  select count(*) into n from public.audit_log
  where table_name = 'parties' and action = 'insert';
  assert n = 3;
  select count(*) into n from public.v_health_check;
  assert n = 0, format('health check has %s rows', n);
end $$;

-- ---------------------------------------------------------------------------
-- 13. Row-level security: a Sales user
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', false);
set role authenticated;

do $$
declare n integer;
begin
  select count(*) into n from public.sales_invoices;
  assert n = 4, n::text;                 -- may read sales
  select count(*) into n from public.payroll_runs;
  assert n = 0;                          -- payroll is hidden (no error, no rows)
  select count(*) into n from public.employee_rates;
  assert n = 0;
  select count(*) into n from public.audit_log;
  assert n = 0;                          -- the audit log is for admins
end $$;

select pg_temp.must_fail(
  $q$insert into public.party_ledger (txn_date, party_id, debit, txn_type, source_table, source_id)
     values ('2026-12-10', '10000000-0000-0000-0000-000000000001', 5, 'invoice', 'x', gen_random_uuid())$q$,
  'permission denied');
select pg_temp.must_fail(
  $q$insert into public.purchase_bills (supplier_id, supplier_bill_no, doc_date)
     values ('10000000-0000-0000-0000-000000000003', 'B/1', '2026-12-05')$q$,
  'row-level security');
-- Sales may post a bill but may not cancel one
select pg_temp.must_fail(
  $q$select public.cancel_sales_invoice('30000000-0000-0000-0000-000000000001', 'try')$q$,
  'NOT_ALLOWED');

-- a user without admin rights cannot post a bill dated beyond the back-date limit
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('30000000-0000-0000-0000-000000000005')$q$,
  'BACKDATE_LIMIT');

reset role;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', false);

-- ---------------------------------------------------------------------------
-- 14. Optimistic locking, payroll lock, business date
-- ---------------------------------------------------------------------------
do $$
declare
  v1 integer;
  v2 integer;
  n  integer;
begin
  -- every change to a draft raises its version by one
  select version into v1 from public.sales_invoices where id = '30000000-0000-0000-0000-000000000005';
  update public.sales_invoices set remarks = 'edit 1'
  where id = '30000000-0000-0000-0000-000000000005' and version = v1;
  get diagnostics n = row_count;
  assert n = 1;
  select version into v2 from public.sales_invoices where id = '30000000-0000-0000-0000-000000000005';
  assert v2 = v1 + 1;
  -- a second save that still holds the old version changes nothing
  update public.sales_invoices set remarks = 'edit 2'
  where id = '30000000-0000-0000-0000-000000000005' and version = v1;
  get diagnostics n = row_count;
  assert n = 0;
  -- a business date is the date in India, whatever the server clock says
  assert (timestamptz '2026-12-31 19:30:00+00' at time zone 'Asia/Kolkata')::date = date '2027-01-01';
end $$;

-- attendance cannot change once that month's payroll is approved
insert into public.payroll_runs (month, fy_id, status, approved_at)
select date '2026-12-01', id, 'approved', now() from public.financial_years where label = '2026-27';
select pg_temp.must_fail(
  $q$update public.attendance set status = 'absent'
     where employee_id = '50000000-0000-0000-0000-000000000001' and att_date = '2026-12-01'$q$,
  'PAYROLL_LOCKED');
select pg_temp.must_fail(
  $q$insert into public.attendance (employee_id, att_date, status)
     values ('50000000-0000-0000-0000-000000000001', '2026-12-02', 'present')$q$,
  'PAYROLL_LOCKED');

select set_config('request.jwt.claim.sub', '', false);

select 'smoke test passed' as result;
