-- Separation of companies. Included by smoke.sql, after its own sections.
--
-- State on entry: company A has four sales bills (two posted, one cancelled,
-- one draft) and an approved payroll for December 2026; company B has one
-- posted bill and one draft. The same codes and names exist in both.
--
-- Company B's Owner now tries to reach company A's data in every way there is.
-- Company A  a0000000-0000-0000-0000-00000000000a   Owner ...0001, Sales ...0002
-- Company B  b0000000-0000-0000-0000-00000000000b   Owner ...0003
-- Platform admin ...0009, a member of no company.

-- ---------------------------------------------------------------------------
-- S1. There is something to hide: A has rows in many tables
-- ---------------------------------------------------------------------------
do $$
declare
  r     record;
  n     integer;
  found integer := 0;
begin
  for r in
    select c.relname
    from pg_class c join pg_namespace ns on ns.oid = c.relnamespace
    where ns.nspname = 'public' and c.relkind = 'r'
      and exists (select 1 from pg_attribute a
                  where a.attrelid = c.oid and a.attname = 'company_id' and not a.attisdropped)
  loop
    execute format('select count(*) from public.%I where company_id = %L',
                   r.relname, 'a0000000-0000-0000-0000-00000000000a') into n;
    if n > 0 then
      found := found + 1;
    end if;
  end loop;
  assert found >= 20, format('company A has rows in only %s tables', found);
end $$;

-- ---------------------------------------------------------------------------
-- S2. B's Owner reads only B, in every table and every view
-- ---------------------------------------------------------------------------
select pg_temp.act_as('00000000-0000-0000-0000-000000000003', 'b0000000-0000-0000-0000-00000000000b');
set role authenticated;

do $$
declare
  r record;
  n integer;
begin
  assert app.current_company_id() = 'b0000000-0000-0000-0000-00000000000b';

  select count(*) into n from public.sales_invoices;
  assert n = 2, format('B sees %s sales bills, expected its own 2', n);
  select count(*) into n from public.sales_invoices
  where id = '30000000-0000-0000-0000-000000000001';
  assert n = 0, 'A''s bill can be read by its id';
  select count(*) into n from public.parties;
  assert n = 1, format('B sees %s parties, expected 1', n);
  select count(*) into n from public.users;
  assert n = 1, format('B sees %s users, expected only its own Owner', n);
  select count(*) into n from public.companies;
  assert n = 1, format('B sees %s companies, expected 1', n);
  select count(*) into n from public.company_members;
  assert n = 1, format('B sees %s memberships, expected 1', n);

  -- every table that has a company: not one row of A
  for r in
    select c.relname
    from pg_class c join pg_namespace ns on ns.oid = c.relnamespace
    where ns.nspname = 'public' and c.relkind = 'r'
      and exists (select 1 from pg_attribute a
                  where a.attrelid = c.oid and a.attname = 'company_id' and not a.attisdropped)
      and has_table_privilege(c.oid, 'select')
  loop
    execute format('select count(*) from public.%I where company_id = %L',
                   r.relname, 'a0000000-0000-0000-0000-00000000000a') into n;
    assert n = 0, format('%s rows of company A are visible in %s', n, r.relname);
  end loop;

  -- every view: not one row of A, and B's own rows are there
  for r in
    select c.relname
    from pg_class c join pg_namespace ns on ns.oid = c.relnamespace
    where ns.nspname = 'public' and c.relkind = 'v'
  loop
    execute format('select count(*) from public.%I where company_id = %L',
                   r.relname, 'a0000000-0000-0000-0000-00000000000a') into n;
    assert n = 0, format('%s rows of company A are visible in view %s', n, r.relname);
  end loop;
  select count(*) into n from public.v_gst_sales_register;
  assert n = 1, format('B''s sales register has %s lines, expected 1', n);
  select count(*) into n from public.v_party_balances where balance = 11800.00;
  assert n = 1, 'B''s customer owes 11,800';
end $$;

-- ---------------------------------------------------------------------------
-- S3. B's Owner cannot write into A, or point B's rows at A's
-- ---------------------------------------------------------------------------
select pg_temp.must_fail(
  $q$insert into public.parties (company_id, code, name, is_customer, state_code)
     values ('a0000000-0000-0000-0000-00000000000a', 'X0001', 'Intruder', true, '08')$q$,
  'row-level security');
select pg_temp.must_fail(
  $q$insert into public.sales_invoices (company_id, bill_type, customer_id, doc_date)
     values ('a0000000-0000-0000-0000-00000000000a', 'gst',
             '10000000-0000-0000-0000-000000000001', '2026-12-12')$q$,
  'row-level security');
-- a bill of B for a customer of A
select pg_temp.must_fail(
  $q$insert into public.sales_invoices (bill_type, customer_id, doc_date)
     values ('gst', '10000000-0000-0000-0000-000000000001', '2026-12-12')$q$,
  'WRONG_PARTY_ROLE');
-- a line of B's draft for an item of A
select pg_temp.must_fail(
  $q$insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
     select '3b000000-0000-0000-0000-000000000002', 2, '20000000-0000-0000-0000-000000000001',
            1, id, 100 from public.units where code = 'NOS'$q$,
  'violates foreign key');

do $$
declare n integer;
begin
  -- updates and deletes aimed at A change nothing
  update public.parties set name = 'Renamed by B'
  where id = '10000000-0000-0000-0000-000000000001';
  get diagnostics n = row_count;
  assert n = 0, 'B renamed A''s customer';
  update public.sales_invoices set remarks = 'touched by B'
  where id = '30000000-0000-0000-0000-000000000005';
  get diagnostics n = row_count;
  assert n = 0, 'B edited A''s draft bill';
  delete from public.sales_invoices where id = '30000000-0000-0000-0000-000000000005';
  get diagnostics n = row_count;
  assert n = 0, 'B deleted A''s draft bill';
  update public.settings set value = '0' where key = 'backdate_days_limit';
  get diagnostics n = row_count;
  assert n = 1, format('B changed %s settings rows, expected only its own 1', n);
  update public.settings set value = '7' where key = 'backdate_days_limit';
  -- a row of B cannot be moved into A
  begin
    update public.parties set company_id = 'a0000000-0000-0000-0000-00000000000a'
    where id = '1b000000-0000-0000-0000-000000000001';
    raise exception 'B moved a party into company A';
  exception
    when insufficient_privilege or foreign_key_violation or unique_violation then null;
  end;
end $$;

-- posting and cancelling A's documents: to B they do not exist
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('30000000-0000-0000-0000-000000000005')$q$, 'NOT_FOUND');
select pg_temp.must_fail(
  $q$select public.cancel_sales_invoice('30000000-0000-0000-0000-000000000001', 'not mine')$q$,
  'NOT_FOUND');

-- the company profile: the Owner edits their own, never the status, never A's
select pg_temp.must_fail(
  $q$update public.companies set status = 'active'
     where id = 'b0000000-0000-0000-0000-00000000000b'$q$,
  'permission denied');
do $$
declare n integer;
begin
  update public.companies set phone = '0281-2222222'
  where id = 'b0000000-0000-0000-0000-00000000000b';
  get diagnostics n = row_count;
  assert n = 1, 'B''s Owner could not edit B''s profile';
  update public.companies set phone = '0000'
  where id = 'a0000000-0000-0000-0000-00000000000a';
  get diagnostics n = row_count;
  assert n = 0, 'B''s Owner edited A''s profile';
end $$;
select pg_temp.must_fail($q$select count(*) from public.platform_staff$q$, 'permission denied');
select pg_temp.must_fail(
  $q$insert into public.users (id, full_name)
     values ('00000000-0000-0000-0000-000000000003', 'Again')$q$,
  'permission denied');

-- ---------------------------------------------------------------------------
-- S4. Asking for a company you do not belong to gives nothing
-- ---------------------------------------------------------------------------
-- B's Owner names company A in the request
reset role;
select pg_temp.act_as('00000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-00000000000a');
set role authenticated;
do $$
declare n integer;
begin
  assert app.current_company_id() is null, 'a non-member was given company A';
  select count(*) into n from public.sales_invoices;
  assert n = 0, format('a non-member read %s sales bills', n);
  select count(*) into n from public.parties;
  assert n = 0;
  select count(*) into n from public.settings;
  assert n = 0;
  select count(*) into n from public.v_party_balances;
  assert n = 0;
  -- the chooser still lists the companies they do belong to
  select count(*) into n from public.companies;
  assert n = 1, format('the chooser shows %s companies, expected 1', n);
end $$;
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('30000000-0000-0000-0000-000000000005')$q$,
  'NO_ACTIVE_COMPANY');
select pg_temp.must_fail(
  $q$insert into public.parties (company_id, code, name, is_customer, state_code)
     values ('a0000000-0000-0000-0000-00000000000a', 'X0002', 'Intruder', true, '08')$q$,
  'row-level security');

-- no company named at all, and a company header that is not an id
reset role;
select pg_temp.act_as('00000000-0000-0000-0000-000000000003', null);
set role authenticated;
do $$
declare n integer;
begin
  assert app.current_company_id() is null;
  select count(*) into n from public.sales_invoices;
  assert n = 0;
  perform set_config('request.headers', '{"x-company-id":"not-an-id"}', false);
  assert app.current_company_id() is null, 'a malformed header was accepted';
  select count(*) into n from public.sales_invoices;
  assert n = 0;
  perform set_config('request.headers', '{"x-company-id":""}', false);
  assert app.current_company_id() is null;
end $$;

-- the platform admin is a member of no company, so reads nothing through the app
reset role;
select pg_temp.act_as('00000000-0000-0000-0000-000000000009', 'a0000000-0000-0000-0000-00000000000a');
set role authenticated;
do $$
declare n integer;
begin
  assert app.current_company_id() is null;
  select count(*) into n from public.sales_invoices;
  assert n = 0, 'platform staff read a client''s bills';
  select count(*) into n from public.companies;
  assert n = 0, 'platform staff listed companies through the client app';
end $$;
reset role;

-- ---------------------------------------------------------------------------
-- S5. Even with row-level security out of the way, links cannot cross
-- ---------------------------------------------------------------------------
-- These run as the superuser, who passes every row rule: the links themselves
-- must refuse.
select pg_temp.act_as('00000000-0000-0000-0000-000000000003', 'b0000000-0000-0000-0000-00000000000b');
select pg_temp.must_fail(
  $q$insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
     select '3b000000-0000-0000-0000-000000000002', 2, '20000000-0000-0000-0000-000000000001',
            1, id, 100 from public.units
     where code = 'NOS' and company_id = 'b0000000-0000-0000-0000-00000000000b'$q$,
  'violates foreign key');
select pg_temp.must_fail(
  $q$insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
     select '3b000000-0000-0000-0000-000000000002', 2, '2b000000-0000-0000-0000-000000000001',
            1, id, 100 from public.units
     where code = 'NOS' and company_id = 'a0000000-0000-0000-0000-00000000000a'$q$,
  'violates foreign key');
select pg_temp.must_fail(
  $q$insert into public.company_members (company_id, user_id, role_id)
     select 'b0000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-000000000002', id
     from public.roles
     where code = 'owner' and company_id = 'a0000000-0000-0000-0000-00000000000a'$q$,
  'violates foreign key');
select pg_temp.must_fail(
  $q$insert into public.items (code, name, item_type, unit_id, hsn_code, tax_category, gst_rate, is_stocked)
     select 'FG-0009', 'Borrowed unit', 'finished_good', id, '8413', 'taxable', 18, true
     from public.units
     where code = 'NOS' and company_id = 'a0000000-0000-0000-0000-00000000000a'$q$,
  'violates foreign key');
-- a ledger row for another company than the one in the request
select pg_temp.must_fail(
  $q$do $do$
     begin
       perform set_config('app.posting', 'on', true);
       insert into public.party_ledger (company_id, txn_date, party_id, debit, txn_type, source_table, source_id)
       values ('a0000000-0000-0000-0000-00000000000a', '2026-12-10',
               '10000000-0000-0000-0000-000000000001', 5, 'invoice', 'x', gen_random_uuid());
     end $do$$q$,
  'NOT_ALLOWED');

-- ---------------------------------------------------------------------------
-- S6. Company status: view-only and closed
-- ---------------------------------------------------------------------------
update public.companies set status = 'read_only' where id = 'b0000000-0000-0000-0000-00000000000b';
set role authenticated;
do $$
declare n integer;
begin
  select count(*) into n from public.sales_invoices;
  assert n = 2, 'a view-only company can still read its bills';
  select count(*) into n from public.v_gst_sales_register;
  assert n = 1, 'a view-only company can still read its reports';
end $$;
select pg_temp.must_fail(
  $q$insert into public.parties (code, name, is_customer, state_code)
     values ('P0002', 'New Customer', true, '24')$q$,
  'row-level security');
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('3b000000-0000-0000-0000-000000000002')$q$,
  'COMPANY_READ_ONLY');
reset role;

update public.companies set status = 'closed' where id = 'b0000000-0000-0000-0000-00000000000b';
set role authenticated;
do $$
declare n integer;
begin
  assert app.current_company_id() is null, 'a closed company can still be entered';
  select count(*) into n from public.sales_invoices;
  assert n = 0;
  select count(*) into n from public.companies;
  assert n = 0, 'a closed company is still in the chooser';
end $$;
reset role;
update public.companies set status = 'active' where id = 'b0000000-0000-0000-0000-00000000000b';

-- ---------------------------------------------------------------------------
-- S7. A module switched off for one company
-- ---------------------------------------------------------------------------
update public.company_modules set is_on = false
where company_id = 'b0000000-0000-0000-0000-00000000000b' and module = 'sales';
set role authenticated;
do $$
declare n integer;
begin
  select count(*) into n from public.sales_invoices;
  assert n = 0, 'bills are readable with the sales module off';
  select count(*) into n from public.parties;
  assert n = 1, 'other modules are untouched';
end $$;
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('3b000000-0000-0000-0000-000000000002')$q$, 'MODULE_OFF');
reset role;
-- company A is not affected
select pg_temp.act_as('00000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-00000000000a');
set role authenticated;
do $$
declare n integer;
begin
  select count(*) into n from public.sales_invoices;
  assert n = 4, 'A lost its bills when B''s sales module went off';
end $$;
reset role;
update public.company_modules set is_on = true
where company_id = 'b0000000-0000-0000-0000-00000000000b' and module = 'sales';

-- ---------------------------------------------------------------------------
-- S8. Membership: switched off, and one person in two companies
-- ---------------------------------------------------------------------------
update public.company_members set is_active = false
where company_id = 'a0000000-0000-0000-0000-00000000000a'
  and user_id = '00000000-0000-0000-0000-000000000002';
select pg_temp.act_as('00000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-00000000000a');
set role authenticated;
do $$
declare n integer;
begin
  assert app.current_company_id() is null, 'a switched-off member still gets in';
  select count(*) into n from public.sales_invoices;
  assert n = 0;
end $$;
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('30000000-0000-0000-0000-000000000005')$q$,
  'NO_ACTIVE_COMPANY');
reset role;
update public.company_members set is_active = true
where company_id = 'a0000000-0000-0000-0000-00000000000a'
  and user_id = '00000000-0000-0000-0000-000000000002';

-- the same when the person, not the membership, is switched off
update public.users set is_active = false where id = '00000000-0000-0000-0000-000000000002';
set role authenticated;
do $$
declare n integer;
begin
  assert app.current_company_id() is null, 'a switched-off user still gets in';
  select count(*) into n from public.sales_invoices;
  assert n = 0;
  select count(*) into n from public.companies;
  assert n = 0, 'a switched-off user still sees the chooser';
end $$;
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('30000000-0000-0000-0000-000000000005')$q$,
  'NO_ACTIVE_COMPANY');
reset role;
update public.users set is_active = true where id = '00000000-0000-0000-0000-000000000002';
set role authenticated;
do $$
declare n integer;
begin
  select count(*) into n from public.sales_invoices;
  assert n = 4, 'the Sales user is back in';
end $$;
reset role;

-- B's Owner makes A's Owner a Viewer in B. The same person is then an Owner
-- in A and a Viewer in B, and each request gets the rights of its own company.
select pg_temp.act_as('00000000-0000-0000-0000-000000000003', 'b0000000-0000-0000-0000-00000000000b');
set role authenticated;
insert into public.company_members (user_id, role_id)
select '00000000-0000-0000-0000-000000000001', id from public.roles where code = 'viewer';
reset role;

select pg_temp.act_as('00000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-00000000000b');
set role authenticated;
do $$
declare n integer;
begin
  assert app.current_company_id() = 'b0000000-0000-0000-0000-00000000000b';
  select count(*) into n from public.sales_invoices;
  assert n = 2, format('as a Viewer in B: %s bills, expected B''s 2', n);
  select count(*) into n from public.companies;
  assert n = 2, 'the chooser shows both companies';
  select count(*) into n from public.audit_log;
  assert n = 0, 'a Viewer read the audit log';
end $$;
select pg_temp.must_fail(
  $q$insert into public.parties (code, name, is_customer, state_code)
     values ('P0003', 'By a viewer', true, '24')$q$,
  'row-level security');
select pg_temp.must_fail(
  $q$select public.post_sales_invoice('3b000000-0000-0000-0000-000000000002')$q$, 'NOT_ALLOWED');
reset role;

select pg_temp.act_as('00000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-00000000000a');
set role authenticated;
do $$
declare n integer;
begin
  select count(*) into n from public.sales_invoices;
  assert n = 4, format('as the Owner in A: %s bills, expected A''s 4', n);
  select count(*) into n from public.audit_log;
  assert n > 0, 'the Owner reads A''s audit log';
  select count(*) into n from public.audit_log where company_id is distinct from app.current_company_id();
  assert n = 0, 'the Owner read audit rows of another company';
end $$;
reset role;

-- ---------------------------------------------------------------------------
-- S9. One company's locks do not bind another
-- ---------------------------------------------------------------------------
-- A has locked November 2026 and approved December's payroll. B has not.
select pg_temp.act_as('00000000-0000-0000-0000-000000000003', 'b0000000-0000-0000-0000-00000000000b');

insert into public.employees (id, emp_code, name, joined_on)
values ('5b000000-0000-0000-0000-000000000001', 'E0001', 'Test Worker', '2026-04-01');
insert into public.attendance (employee_id, att_date, status)
values ('5b000000-0000-0000-0000-000000000001', '2026-12-01', 'present');

insert into public.sales_invoices (id, bill_type, customer_id, doc_date)
values ('3b000000-0000-0000-0000-000000000003', 'gst',
        '1b000000-0000-0000-0000-000000000001', '2026-11-28');
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select '3b000000-0000-0000-0000-000000000003', 1, '2b000000-0000-0000-0000-000000000001',
       1, id, 10000 from public.units where code = 'NOS' and company_id = app.current_company_id();
do $$
declare v_no text;
begin
  v_no := public.post_sales_invoice('3b000000-0000-0000-0000-000000000003');
  assert v_no = 'INV/26-27/0002', v_no;      -- B's second number, whatever A has issued
end $$;

-- B changes its own back-date limit; A's stays as it was
update public.settings set value = '30'
where key = 'backdate_days_limit' and company_id = app.current_company_id();
do $$
begin
  assert app.setting_num('backdate_days_limit') = 30;
  assert app.setting_num('backdate_days_limit', 'a0000000-0000-0000-0000-00000000000a') = 7;
end $$;
update public.settings set value = '7'
where key = 'backdate_days_limit' and company_id = app.current_company_id();

-- leave things as the concurrency test expects: back in company A as its Owner
select pg_temp.act_as('00000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-00000000000a');
