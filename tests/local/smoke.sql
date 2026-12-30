-- Smoke test for the schema, the guards, the reference posting functions and
-- the separation of companies.
-- Run by tests/local/run.sh on a freshly migrated scratch database.
-- Every check raises on failure; reaching the last line means all passed.
--
-- Two companies are used throughout. Company A (Rajasthan) runs the posting
-- tests; company B (Gujarat) holds the same codes and names, takes the same
-- document numbers, and then tries to reach A's data in every way it can.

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
  assert n = 66, format('expected 66 tables, found %s', n);
  -- a visitor who is not signed in has no right on any table, view or function
  select count(*) into n from information_schema.role_table_grants
  where grantee = 'anon' and table_schema = 'public';
  assert n = 0, format('anon holds %s rights on tables or views', n);
  select count(*) into n
  from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
  where ns.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute');
  assert n = 0, format('anon can run %s functions', n);
  -- a signed-in user may read and write rows but never empty a table, and the
  -- trusted role holds the same four rights and no more
  select count(*) into n from information_schema.role_table_grants
  where table_schema = 'public' and grantee in ('authenticated', 'service_role')
    and privilege_type not in ('SELECT', 'INSERT', 'UPDATE', 'DELETE');
  assert n = 0, format('%s rights beyond select, insert, update and delete', n);
  assert has_table_privilege('authenticated', 'public.sales_invoices', 'select');
  assert has_table_privilege('authenticated', 'public.v_party_balances', 'select');
  assert not has_table_privilege('authenticated', 'public.v_party_balances', 'insert');
  assert not has_table_privilege('authenticated', 'public.party_ledger', 'insert');
  -- a signed-in user cannot run the set-up helper or see the platform team
  assert not has_function_privilege('authenticated', 'app.seed_company(uuid, date)', 'execute');
  assert not has_table_privilege('authenticated', 'public.platform_staff', 'select');
  -- every view carries the company, so a job that sees all companies can filter
  select count(*) into n
  from pg_class c join pg_namespace ns on ns.oid = c.relnamespace
  where ns.nspname = 'public' and c.relkind = 'v'
    and not exists (select 1 from pg_attribute a
                    where a.attrelid = c.oid and a.attname = 'company_id');
  assert n = 0, format('%s views have no company_id', n);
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

-- Acts as a user working in a company, as a real request does: the user id
-- comes from the sign-in token and the company from the x-company-id header.
create or replace function pg_temp.act_as(p_user uuid, p_company uuid) returns void
language plpgsql as
$$
begin
  perform set_config('request.jwt.claim.sub', coalesce(p_user::text, ''), false);
  perform set_config('request.headers',
                     case when p_company is null then '{}'
                          else json_build_object('x-company-id', p_company)::text end,
                     false);
end
$$;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000001', 'owner-a@test.local'),
  ('00000000-0000-0000-0000-000000000002', 'sales-a@test.local'),
  ('00000000-0000-0000-0000-000000000003', 'owner-b@test.local'),
  ('00000000-0000-0000-0000-000000000009', 'staff@test.local');

insert into public.users (id, full_name) values
  ('00000000-0000-0000-0000-000000000001', 'Owner of A'),
  ('00000000-0000-0000-0000-000000000002', 'Sales of A'),
  ('00000000-0000-0000-0000-000000000003', 'Owner of B'),
  ('00000000-0000-0000-0000-000000000009', 'Platform Admin');

insert into public.platform_staff (user_id, staff_role)
values ('00000000-0000-0000-0000-000000000009', 'admin');

-- A client's own user cannot create a company; the platform team can.
select pg_temp.act_as('00000000-0000-0000-0000-000000000001', null);
select pg_temp.must_fail(
  $q$select public.create_company('Sneaky Pumps', 'Somewhere', 'Jaipur', '08', '302012', false)$q$,
  'NOT_ALLOWED');

select pg_temp.act_as('00000000-0000-0000-0000-000000000009', null);
select public.create_company(
  p_legal_name     => 'Test Pumps Private Limited',
  p_address_line1  => 'Industrial Area',
  p_city           => 'Jaipur',
  p_state_code     => '08',
  p_pincode        => '302012',
  p_gst_registered => true,
  p_gstin          => pg_temp.make_gstin('08AAACT1234A1Z'),
  p_owner_user_id  => '00000000-0000-0000-0000-000000000001',
  p_first_fy_start => '2026-04-01',
  p_id             => 'a0000000-0000-0000-0000-00000000000a') as company_a \gset
select public.create_company(
  p_legal_name     => 'Other Pumps Private Limited',
  p_address_line1  => 'GIDC Estate',
  p_city           => 'Rajkot',
  p_state_code     => '24',
  p_pincode        => '360003',
  p_gst_registered => true,
  p_gstin          => pg_temp.make_gstin('24AAACO5678B1Z'),
  p_owner_user_id  => '00000000-0000-0000-0000-000000000003',
  p_first_fy_start => '2026-04-01',
  p_id             => 'b0000000-0000-0000-0000-00000000000b') as company_b \gset
-- the same id again cannot make a second company
select pg_temp.must_fail(
  $q$select public.create_company('Twice Pumps', 'Somewhere', 'Jaipur', '08', '302012', false,
            p_id => 'a0000000-0000-0000-0000-00000000000a')$q$,
  'duplicate key');

-- Each company has its own full set of starter data.
do $$
declare
  c uuid;
  n integer;
begin
  foreach c in array array['a0000000-0000-0000-0000-00000000000a', 'b0000000-0000-0000-0000-00000000000b']::uuid[] loop
    select count(*) into n from public.roles where company_id = c;
    assert n = 7, format('roles: %s', n);
    select count(*) into n from public.role_permissions where company_id = c;
    assert n = 81, format('role permissions: %s', n);
    select count(*) into n from public.company_modules where company_id = c and is_on;
    assert n = 17, format('modules: %s', n);
    select count(*) into n from public.units where company_id = c;
    assert n = 8, format('units: %s', n);
    select count(*) into n from public.settings where company_id = c;
    assert n = 16, format('settings: %s', n);
    select count(*) into n from public.financial_years where company_id = c;
    assert n = 2, format('financial years: %s', n);
    select count(*) into n from public.number_series where company_id = c;
    assert n = 34, format('number series: %s', n);
    select count(*) into n from public.company_members where company_id = c;
    assert n = 1, format('members: %s', n);
  end loop;
  select count(*) into n from public.financial_years
  where company_id = 'a0000000-0000-0000-0000-00000000000a' and label = '2026-27' and short_label = '26-27'
    and start_date = date '2026-04-01' and end_date = date '2027-03-31';
  assert n = 1, 'the first financial year is 2026-27';
end $$;

-- A company made without a first year gets the year that holds today.
do $$
declare
  c uuid;
  n integer;
begin
  c := public.create_company('Third Pumps', 'Somewhere', 'Pune', '27', '411001', false);
  select count(*) into n from public.financial_years
  where company_id = c and app.today() between start_date and end_date;
  assert n = 1, 'the current financial year exists';
  select count(*) into n from public.company_members where company_id = c;
  assert n = 0, 'no owner was named, so the company has no members yet';
end $$;

-- Company A: its Owner adds a Sales user, then customers and items.
select pg_temp.act_as('00000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-00000000000a');
do $$
begin
  assert app.current_company_id() = 'a0000000-0000-0000-0000-00000000000a';
end $$;

insert into public.company_members (user_id, role_id)
select '00000000-0000-0000-0000-000000000002', id from public.roles
where code = 'sales' and company_id = app.current_company_id();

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
       id, '8413', 'taxable', 18, true from public.units where code = 'NOS' and company_id = app.current_company_id();
insert into public.items (id, code, name, item_type, unit_id, hsn_code, tax_category, gst_rate, is_stocked)
select '20000000-0000-0000-0000-000000000002', 'CH-0001', 'Freight', 'charge',
       id, '9965', 'taxable', 18, false from public.units where code = 'NOS' and company_id = app.current_company_id();

-- Company B: the same code, name and GSTIN for its customer, and the same item
-- code. Uniqueness is per company, so none of this collides with A.
select pg_temp.act_as('00000000-0000-0000-0000-000000000003', 'b0000000-0000-0000-0000-00000000000b');
insert into public.parties (id, code, name, is_customer, state_code, gst_treatment, gstin, pan, credit_days)
values
  ('1b000000-0000-0000-0000-000000000001', 'P0001', 'Jaipur Dealer', true, '08', 'registered',
   pg_temp.make_gstin('08AAACJ1111A1Z'), 'AAACJ1111A', 0);
insert into public.items (id, code, name, item_type, unit_id, hsn_code, tax_category, gst_rate, is_stocked)
select '2b000000-0000-0000-0000-000000000001', 'FG-0001', 'Submersible Pump 1 HP', 'finished_good',
       id, '8413', 'taxable', 18, true from public.units where code = 'NOS' and company_id = app.current_company_id();

do $$
declare n integer;
begin
  select count(*) into n from public.parties where code = 'P0001';
  assert n = 2, 'the same party code exists once in each company';
  select count(distinct company_id) into n from public.items where code = 'FG-0001';
  assert n = 2, 'the same item code exists once in each company';
end $$;

select pg_temp.act_as('00000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-00000000000a');

-- The helpers above are also called while acting as a signed-in user. On a
-- server where nobody may run a new function until told so, say so.
grant execute on function pg_temp.must_fail(text, text) to authenticated;
grant execute on function pg_temp.act_as(uuid, uuid) to authenticated;
grant execute on function pg_temp.make_gstin(text) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. Post a GST bill inside the state: CGST + SGST, rounding, numbering
--    2 pumps at 12,450.50 less 500 discount, plus freight 850
-- ---------------------------------------------------------------------------
insert into public.sales_invoices (id, bill_type, customer_id, doc_date)
values ('30000000-0000-0000-0000-000000000001', 'gst',
        '10000000-0000-0000-0000-000000000001', '2026-12-10');

insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate, discount)
select '30000000-0000-0000-0000-000000000001', 1, '20000000-0000-0000-0000-000000000001',
       2, id, 12450.50, 500 from public.units where code = 'NOS' and company_id = app.current_company_id();
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select '30000000-0000-0000-0000-000000000001', 2, '20000000-0000-0000-0000-000000000002',
       1, id, 850 from public.units where code = 'NOS' and company_id = app.current_company_id();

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
-- 4a. Company B posts its first bill and gets the same number A just took:
--     numbering runs per company. B is in Gujarat, its customer in Rajasthan,
--     so the same customer that paid CGST + SGST to A pays IGST to B.
-- ---------------------------------------------------------------------------
select pg_temp.act_as('00000000-0000-0000-0000-000000000003', 'b0000000-0000-0000-0000-00000000000b');

insert into public.sales_invoices (id, bill_type, customer_id, doc_date)
values ('3b000000-0000-0000-0000-000000000001', 'gst',
        '1b000000-0000-0000-0000-000000000001', '2026-12-10');
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select '3b000000-0000-0000-0000-000000000001', 1, '2b000000-0000-0000-0000-000000000001',
       1, id, 10000 from public.units where code = 'NOS' and company_id = app.current_company_id();
-- a second bill stays a draft, for the separation tests
insert into public.sales_invoices (id, bill_type, customer_id, doc_date)
values ('3b000000-0000-0000-0000-000000000002', 'gst',
        '1b000000-0000-0000-0000-000000000001', '2026-12-10');
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select '3b000000-0000-0000-0000-000000000002', 1, '2b000000-0000-0000-0000-000000000001',
       1, id, 5000 from public.units where code = 'NOS' and company_id = app.current_company_id();

do $$
declare
  v_no text;
  i    public.sales_invoices;
  n    integer;
begin
  v_no := public.post_sales_invoice('3b000000-0000-0000-0000-000000000001');
  assert v_no = 'INV/26-27/0001', v_no;
  select * into i from public.sales_invoices where id = '3b000000-0000-0000-0000-000000000001';
  assert i.company_id = 'b0000000-0000-0000-0000-00000000000b';
  assert i.is_interstate and i.place_of_supply = '08';
  assert i.igst_total = 1800.00 and i.cgst_total = 0 and i.sgst_total = 0;
  assert i.grand_total = 11800.00, i.grand_total::text;
  select count(*) into n from public.party_ledger where company_id = 'b0000000-0000-0000-0000-00000000000b';
  assert n = 1, 'B has one ledger row';
  select count(*) into n from public.party_ledger
  where company_id = 'a0000000-0000-0000-0000-00000000000a' and source_id = '3b000000-0000-0000-0000-000000000001';
  assert n = 0, 'B''s bill wrote nothing to A''s ledger';
  select count(*) into n from public.sales_invoices where doc_no = 'INV/26-27/0001';
  assert n = 2, 'both companies hold bill INV/26-27/0001';
end $$;

select pg_temp.act_as('00000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-00000000000a');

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
       3, id, 9999.99 from public.units where code = 'NOS' and company_id = app.current_company_id();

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
       1, id, 11000 from public.units where code = 'NOS' and company_id = app.current_company_id();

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
  select count(*) into n from public.v_non_gst_register
  where has_taxable_item and company_id = app.current_company_id();
  assert n = 1;
  select count(*) into n from public.v_gst_sales_register
  where company_id = app.current_company_id();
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
       0.5, id, 10000 from public.units where code = 'NOS' and company_id = app.current_company_id();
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
  select count(*) into n from public.v_gst_sales_register
  where company_id = app.current_company_id();
  assert n = 2, n::text;                             -- the cancelled bill leaves the register
end $$;

select pg_temp.must_fail(
  $q$select public.cancel_sales_invoice('30000000-0000-0000-0000-000000000002', 'again')$q$,
  'NOT_POSTED');

-- ---------------------------------------------------------------------------
-- 10. A locked month takes no entries
-- ---------------------------------------------------------------------------
insert into public.period_locks (fy_id, month)
select id, date '2026-11-01' from public.financial_years
where label = '2026-27' and company_id = app.current_company_id();

insert into public.sales_invoices (id, bill_type, customer_id, doc_date)
values ('30000000-0000-0000-0000-000000000005', 'gst',
        '10000000-0000-0000-0000-000000000001', '2026-11-28');
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select '30000000-0000-0000-0000-000000000005', 1, '20000000-0000-0000-0000-000000000001',
       1, id, 10000 from public.units where code = 'NOS' and company_id = app.current_company_id();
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
            1, id, 100, 150 from public.units where code = 'NOS' and company_id = app.current_company_id()$q$,
  'check');
select pg_temp.must_fail(
  $q$insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
     select '30000000-0000-0000-0000-000000000005', 2, '20000000-0000-0000-0000-000000000001',
            0, id, 100 from public.units where code = 'NOS' and company_id = app.current_company_id()$q$,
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
  where table_name = 'sales_invoices' and action = 'post'
    and company_id = app.current_company_id();
  assert n = 3, n::text;
  select count(*) into n from public.audit_log
  where table_name = 'sales_invoices' and action = 'cancel' and reason = 'Wrong customer'
    and company_id = app.current_company_id();
  assert n = 1;
  select count(*) into n from public.audit_log
  where table_name = 'parties' and action = 'insert'
    and company_id = app.current_company_id();
  assert n = 3;
  -- every audit row of a company table names its company
  select count(*) into n from public.audit_log
  where company_id is null and table_name not in ('users', 'platform_staff');
  assert n = 0, format('%s audit rows have no company', n);
  select count(*) into n from public.v_health_check;
  assert n = 0, format('health check has %s rows', n);
end $$;

-- ---------------------------------------------------------------------------
-- 13. Row-level security: a Sales user
-- ---------------------------------------------------------------------------
select pg_temp.act_as('00000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-00000000000a');
set role authenticated;

do $$
declare n integer;
begin
  select count(*) into n from public.sales_invoices;
  assert n = 4, n::text;                 -- may read sales: A's four bills, none of B's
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
select pg_temp.act_as('00000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-00000000000a');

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
select date '2026-12-01', id, 'approved', now() from public.financial_years
where label = '2026-27' and company_id = app.current_company_id();
select pg_temp.must_fail(
  $q$update public.attendance set status = 'absent'
     where employee_id = '50000000-0000-0000-0000-000000000001' and att_date = '2026-12-01'$q$,
  'PAYROLL_LOCKED');
select pg_temp.must_fail(
  $q$insert into public.attendance (employee_id, att_date, status)
     values ('50000000-0000-0000-0000-000000000001', '2026-12-02', 'present')$q$,
  'PAYROLL_LOCKED');

\ir separation.sql

select pg_temp.act_as(null, null);

do $$
declare n integer;
begin
  select count(*) into n from public.v_health_check;
  assert n = 0, format('health check has %s rows', n);
end $$;

select 'smoke test passed' as result;
