-- 0009 Company links, guards, audit trail and row-level security.
--
--   0. Company pass: every table joins a company, every link between two
--      company tables carries the company, every uniqueness rule is per company
--   1. Append-only guards on the ledgers
--   2. Audit trigger on every table that can be edited
--   3. Row-level security on every table: the row's company must be the
--      request's company, then role_permissions decides
--   4. A self-check that fails the migration if any table was missed
--
-- When a later migration adds a table: call app.add_stamps (or
-- app.add_company) on it, declare its links to other company tables with
-- (company_id, <column>) or run app.company_pass() to convert them, give it
-- row rules that test the company, attach app.audit() to it, and end the
-- migration with: select app.self_check();

-- ---------------------------------------------------------------------------
-- 0. Company pass
-- ---------------------------------------------------------------------------
-- users, companies and platform_staff are shared by all companies. audit_log
-- carries a company where the changed row has one.
-- The pass is a function so that a later migration which adds tables can run
-- it again: it only touches what does not carry the company yet.
create or replace function app.company_pass() returns void
language plpgsql as
$$
declare
  shared constant text[] := array['users','companies','platform_staff','audit_log'];
  r record;
begin
  -- a. Every remaining table joins a company.
  for r in
    select c.oid::regclass as tbl
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r'
      and c.relname <> all (shared)
      and not exists (select 1 from pg_attribute a
                      where a.attrelid = c.oid and a.attname = 'company_id'
                        and not a.attisdropped)
  loop
    perform app.add_company(r.tbl);
  end loop;

  -- b. A link between two company tables carries the company, so a row can
  --    only point to a row of its own company.
  for r in
    select con.conrelid::regclass as tbl, con.conname,
           con.confrelid::regclass as parent, a.attname as col, con.confdeltype
    from pg_constraint con
    join pg_class c on c.oid = con.conrelid
    join pg_namespace n on n.oid = c.relnamespace
    join pg_class p on p.oid = con.confrelid and p.relnamespace = n.oid
    join pg_attribute a on a.attrelid = con.conrelid and a.attnum = con.conkey[1]
    join pg_attribute pa on pa.attrelid = con.confrelid and pa.attnum = con.confkey[1]
    where n.nspname = 'public' and con.contype = 'f'
      and array_length(con.conkey, 1) = 1
      and pa.attname = 'id'
      and c.relname <> all (shared)
      and p.relname <> all (shared)
  loop
    execute format('alter table %s drop constraint %I', r.tbl, r.conname);
    execute format(
      'alter table %s add constraint %I
         foreign key (company_id, %I) references %s (company_id, id)%s',
      r.tbl, r.conname, r.col, r.parent,
      case r.confdeltype
        when 'c' then ' on delete cascade'
        when 'r' then ' on delete restrict'
        when 'n' then format(' on delete set null (%I)', r.col)
        else ''
      end);
  end loop;

  -- c. Uniqueness is per company: constraints first, then plain unique indexes.
  for r in
    select con.conrelid::regclass as tbl, con.conname, con.contype,
           (select string_agg(quote_ident(a.attname), ', ' order by k.ord)
            from unnest(con.conkey) with ordinality as k(attnum, ord)
            join pg_attribute a on a.attrelid = con.conrelid and a.attnum = k.attnum) as cols
    from pg_constraint con
    join pg_class c on c.oid = con.conrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and con.contype in ('u', 'p')
      and c.relname <> all (shared)
      and not exists (select 1 from unnest(con.conkey) as k(attnum)
                      join pg_attribute a on a.attrelid = con.conrelid and a.attnum = k.attnum
                      where a.attname = 'company_id')
  loop
    continue when r.contype = 'p' and r.cols = 'id';
    execute format('alter table %s drop constraint %I', r.tbl, r.conname);
    execute format('alter table %s add constraint %I %s (company_id, %s)',
                   r.tbl, r.conname,
                   case r.contype when 'p' then 'primary key' else 'unique' end, r.cols);
  end loop;

  for r in
    select i.indexrelid::regclass as idx, pg_get_indexdef(i.indexrelid) as def
    from pg_index i
    join pg_class c on c.oid = i.indrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and i.indisunique and not i.indisprimary
      and c.relname <> all (shared)
      and not exists (select 1 from pg_constraint con where con.conindid = i.indexrelid)
      and not exists (select 1 from pg_attribute a
                      where a.attrelid = i.indrelid and a.attnum = any (i.indkey)
                        and a.attname = 'company_id')
  loop
    execute format('drop index %s', r.idx);
    execute regexp_replace(r.def, ' USING btree \(', ' USING btree (company_id, ');
  end loop;
end
$$;

select app.company_pass();

-- ---------------------------------------------------------------------------
-- 1. Append-only guards
-- ---------------------------------------------------------------------------

-- Rows of a ledger can never be updated or deleted.
create or replace function app.forbid_change() returns trigger
language plpgsql as
$$
begin
  raise exception 'APPEND_ONLY: % rows cannot be %', tg_table_name,
    case tg_op when 'UPDATE' then 'updated' when 'DELETE' then 'deleted' else 'truncated' end;
end
$$;

-- Ledger rows are inserted only by posting functions, and only into an open period.
create or replace function app.guard_ledger_insert() returns trigger
language plpgsql as
$$
declare
  v_date date := coalesce((to_jsonb(new) ->> 'posting_date')::date,
                          (to_jsonb(new) ->> 'txn_date')::date);
begin
  if not app.is_posting() then
    raise exception 'USE_POST_FUNCTION: % is written only by posting functions', tg_table_name;
  end if;
  if not app.in_company(new.company_id) then
    raise exception 'NOT_ALLOWED: % row belongs to another company', tg_table_name
      using errcode = '42501';
  end if;
  perform app.assert_period_open(v_date, new.company_id);
  return new;
end
$$;

-- Tables written only by functions (caches, allocations, payroll lines).
create or replace function app.guard_function_only() returns trigger
language plpgsql as
$$
begin
  if not app.is_posting() then
    raise exception 'USE_POST_FUNCTION: % is written only by posting functions', tg_table_name;
  end if;
  return coalesce(new, old);
end
$$;

-- stock_ledger, party_ledger: insert-only.
create trigger trg_guard_insert before insert on public.stock_ledger
  for each row execute function app.guard_ledger_insert();
create trigger trg_forbid_change before update or delete on public.stock_ledger
  for each row execute function app.forbid_change();
create trigger trg_forbid_truncate before truncate on public.stock_ledger
  for each statement execute function app.forbid_change();

create trigger trg_guard_insert before insert on public.party_ledger
  for each row execute function app.guard_ledger_insert();
create trigger trg_forbid_change before update or delete on public.party_ledger
  for each row execute function app.forbid_change();
create trigger trg_forbid_truncate before truncate on public.party_ledger
  for each statement execute function app.forbid_change();

-- cash_ledger: insert-only, except that bank reconciliation may set
-- reconciled_on and statement_ref.
create or replace function app.guard_cash_ledger_update() returns trigger
language plpgsql as
$$
begin
  if (to_jsonb(new) - 'reconciled_on' - 'statement_ref')
     is distinct from
     (to_jsonb(old) - 'reconciled_on' - 'statement_ref') then
    raise exception 'APPEND_ONLY: only reconciled_on and statement_ref of cash_ledger may change';
  end if;
  return new;
end
$$;

create trigger trg_guard_insert before insert on public.cash_ledger
  for each row execute function app.guard_ledger_insert();
create trigger trg_guard_update before update on public.cash_ledger
  for each row execute function app.guard_cash_ledger_update();
create trigger trg_forbid_delete before delete on public.cash_ledger
  for each row execute function app.forbid_change();
create trigger trg_forbid_truncate before truncate on public.cash_ledger
  for each statement execute function app.forbid_change();

-- audit_log: insert-only, no exceptions.
create trigger trg_forbid_change before update or delete on public.audit_log
  for each row execute function app.forbid_change();
create trigger trg_forbid_truncate before truncate on public.audit_log
  for each statement execute function app.forbid_change();

-- stock_layer_issues: inserted by posting functions, never changed.
create trigger trg_guard_insert before insert on public.stock_layer_issues
  for each row execute function app.guard_function_only();
create trigger trg_forbid_change before update or delete on public.stock_layer_issues
  for each row execute function app.forbid_change();

-- stock_layers: created by posting functions; only the remaining quantity and value may change.
create or replace function app.guard_stock_layer_update() returns trigger
language plpgsql as
$$
begin
  if not app.is_posting() then
    raise exception 'USE_POST_FUNCTION: stock_layers is written only by posting functions';
  end if;
  if (to_jsonb(new) - 'qty_remaining' - 'value_remaining')
     is distinct from
     (to_jsonb(old) - 'qty_remaining' - 'value_remaining') then
    raise exception 'APPEND_ONLY: only qty_remaining and value_remaining of stock_layers may change';
  end if;
  return new;
end
$$;

create trigger trg_guard_insert before insert on public.stock_layers
  for each row execute function app.guard_function_only();
create trigger trg_guard_update before update on public.stock_layers
  for each row execute function app.guard_stock_layer_update();
create trigger trg_forbid_delete before delete on public.stock_layers
  for each row execute function app.forbid_change();

-- Caches, allocations and payroll lines: written only by functions.
create trigger trg_function_only before insert or update or delete on public.stock_balances
  for each row execute function app.guard_function_only();
create trigger trg_function_only before insert or update or delete on public.receipt_allocations
  for each row execute function app.guard_function_only();
create trigger trg_function_only before insert or update or delete on public.payment_allocations
  for each row execute function app.guard_function_only();
create trigger trg_function_only before insert or update or delete on public.payroll_lines
  for each row execute function app.guard_function_only();
create trigger trg_function_only before insert or update or delete on public.cash_day_closes
  for each row execute function app.guard_function_only();

-- ---------------------------------------------------------------------------
-- 2. Audit trail
-- ---------------------------------------------------------------------------
-- Written by the database on every insert, update and delete. There is no
-- setting that turns it off, and audit_log itself cannot be changed.
create or replace function app.audit() returns trigger
language plpgsql security definer set search_path = public, app as
$$
declare
  v_old jsonb := case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end;
  v_new jsonb := case when tg_op in ('INSERT','UPDATE') then to_jsonb(new) end;
begin
  if tg_op = 'UPDATE'
     and (v_new - 'updated_at' - 'updated_by' - 'version')
         = (v_old - 'updated_at' - 'updated_by' - 'version') then
    return new;               -- nothing of substance changed
  end if;
  insert into audit_log (company_id, user_id, table_name, row_id, action, old_values, new_values)
  values (
    case tg_table_name
      when 'companies' then (coalesce(v_new, v_old) ->> 'id')::uuid
      else (coalesce(v_new, v_old) ->> 'company_id')::uuid
    end,
    (select u.id from users u where u.id = auth.uid()),
    tg_table_name,
    coalesce(coalesce(v_new, v_old) ->> 'id',
             coalesce(v_new, v_old) ->> 'key',
             coalesce(v_new, v_old) ->> 'user_id',
             ''),
    lower(tg_op), v_old, v_new);
  return coalesce(new, old);
end
$$;

-- Records a business action (post, cancel, approve ...) from a posting function.
create or replace function app.log_action(
  p_table text, p_row_id uuid, p_action text, p_reason text default null,
  p_details jsonb default null,
  p_company uuid default app.current_company_id()) returns void
language sql security definer set search_path = public, app as
$$
  insert into audit_log (company_id, user_id, table_name, row_id, action, new_values, reason)
  values (p_company, (select u.id from users u where u.id = auth.uid()),
          p_table, p_row_id::text, p_action, p_details, p_reason)
$$;

-- Attach the audit trigger to every editable table. The insert-only ledgers
-- and the derived stock tables are their own trail and are left out, except
-- cash_ledger, whose reconciliation updates are audited.
do $$
declare
  t record;
begin
  for t in
    select c.relname
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r'
      and c.relname not in ('audit_log','stock_ledger','party_ledger',
                            'stock_layers','stock_layer_issues','stock_balances','cash_ledger')
  loop
    execute format(
      'create trigger trg_audit after insert or update or delete on public.%I
         for each row execute function app.audit()', t.relname);
  end loop;
end $$;

create trigger trg_audit after update on public.cash_ledger
  for each row execute function app.audit();

-- ---------------------------------------------------------------------------
-- 3. Row-level security
-- ---------------------------------------------------------------------------
-- Rights first, then rules. What a new table is granted by default differs
-- from one platform to the next (a Supabase project may grant everything to
-- anon and authenticated, or nothing; a plain PostgreSQL server grants
-- nothing). So start from nothing and say exactly what each role gets: a
-- signed-in person may read and write rows, subject to the rules below, and
-- nothing else (no TRUNCATE, which row rules do not cover).
revoke all on all tables in schema public from anon, authenticated, service_role;
revoke all on all sequences in schema public from anon, authenticated, service_role;
grant select, insert, update, delete on all tables in schema public to authenticated, service_role;
grant usage, select on all sequences in schema public to authenticated, service_role;

-- Every rule first requires the row's company to be the request's company.
-- The (select ...) wrapper makes the database work that out once per query.
-- read_module  'all'  = every active member of the company may read
--              module = members whose role can view that module
-- write_module null   = no direct writes (posting functions only)
--              module = members whose role can create in that module
do $$
declare
  m record;
  co constant text := 'company_id = (select app.current_company_id())';
begin
  for m in
    select * from (values
      -- setup and control
      ('roles',                  'all',               'admin'),
      ('role_permissions',       'all',               'admin'),
      ('company_modules',        'all',               null),
      ('financial_years',        'all',               'admin'),
      ('period_locks',           'all',               'admin'),
      ('number_series',          'all',               'admin'),
      ('settings',               'all',               'admin'),
      ('audit_log',              'admin',             null),
      -- masters
      ('units',                  'all',               'masters_other'),
      ('locations',              'all',               'masters_other'),
      ('departments',            'all',               'masters_other'),
      ('shifts',                 'all',               'masters_other'),
      ('machines',               'all',               'masters_other'),
      ('accounts',               'all',               'masters_other'),
      ('expense_categories',     'all',               'masters_other'),
      ('payment_modes',          'all',               'masters_other'),
      ('holidays',               'all',               'masters_other'),
      ('rejection_reasons',      'all',               'masters_other'),
      ('unit_conversions',       'all',               'masters_items'),
      ('parties',                'masters_parties',   'masters_parties'),
      ('items',                  'masters_items',     'masters_items'),
      ('bom',                    'masters_items',     'masters_items'),
      ('bom_lines',              'masters_items',     'masters_items'),
      ('employees',              'masters_employees', 'masters_employees'),
      ('employee_rates',         'payroll',           'payroll'),
      -- stock
      ('stock_ledger',           'stock',             null),
      ('stock_layers',           'stock',             null),
      ('stock_layer_issues',     'stock',             null),
      ('stock_balances',         'stock',             null),
      ('stock_adjustments',      'stock',             'stock'),
      ('stock_adjustment_lines', 'stock',             'stock'),
      -- sales
      ('sales_invoices',         'sales',             'sales'),
      ('sales_invoice_lines',    'sales',             'sales'),
      ('sales_returns',          'sales',             'sales'),
      ('sales_return_lines',     'sales',             'sales'),
      ('customer_receipts',      'receipts_payments', 'receipts_payments'),
      ('receipt_allocations',    'receipts_payments', null),
      ('dispatches',             'dispatch',          'dispatch'),
      ('dispatch_lines',         'dispatch',          'dispatch'),
      -- purchases
      ('purchase_bills',         'purchases',         'purchases'),
      ('purchase_bill_lines',    'purchases',         'purchases'),
      ('purchase_returns',       'purchases',         'purchases'),
      ('purchase_return_lines',  'purchases',         'purchases'),
      ('supplier_payments',      'receipts_payments', 'receipts_payments'),
      ('payment_allocations',    'receipts_payments', null),
      -- production
      ('production_batches',     'production',        'production'),
      ('production_consumption', 'production',        'production'),
      -- people
      ('attendance',             'attendance',        'attendance'),
      ('piece_work',             'attendance',        'attendance'),
      ('employee_advances',      'payroll',           'payroll'),
      ('payroll_runs',           'payroll',           'payroll'),
      ('payroll_lines',          'payroll',           null),
      ('salary_payments',        'payroll',           'payroll'),
      -- money, expenses, maintenance
      ('party_ledger',           'receipts_payments', null),
      ('cash_ledger',            'cash_bank',         null),
      ('account_transfers',      'cash_bank',         'cash_bank'),
      ('other_cash_entries',     'cash_bank',         'cash_bank'),
      ('maintenance_jobs',       'maintenance',       'maintenance'),
      ('maintenance_schedules',  'maintenance',       'maintenance'),
      ('cash_day_closes',        'expenses',          null)
    ) as x(tbl, read_module, write_module)
  loop
    execute format('alter table public.%I enable row level security', m.tbl);
    if m.read_module = 'all' then
      execute format(
        'create policy %I on public.%I for select to authenticated
           using (%s)',
        m.tbl || '_read', m.tbl, co);
    else
      execute format(
        'create policy %I on public.%I for select to authenticated
           using (%s and (select app.can(%L, ''view'')))',
        m.tbl || '_read', m.tbl, co, m.read_module);
    end if;
    if m.write_module is not null then
      execute format(
        'create policy %I on public.%I for insert to authenticated
           with check (%s and (select app.can(%L, ''create'')))',
        m.tbl || '_insert', m.tbl, co, m.write_module);
      execute format(
        'create policy %I on public.%I for update to authenticated
           using (%s and (select app.can(%L, ''create'')))
           with check (%s and (select app.can(%L, ''create'')))',
        m.tbl || '_update', m.tbl, co, m.write_module, co, m.write_module);
      execute format(
        'create policy %I on public.%I for delete to authenticated
           using (%s and (select app.can(%L, ''create'')))',
        m.tbl || '_delete', m.tbl, co, m.write_module);
    else
      execute format(
        'revoke insert, update, delete, truncate on public.%I from authenticated', m.tbl);
    end if;
  end loop;
end $$;

-- expenses: a role limited to its own entries sees and edits only those.
alter table public.expenses enable row level security;
create policy expenses_read on public.expenses for select to authenticated
  using (company_id = (select app.current_company_id())
         and (select app.can('expenses', 'view'))
         and (not (select app.own_only('expenses')) or created_by = (select auth.uid())));
create policy expenses_insert on public.expenses for insert to authenticated
  with check (company_id = (select app.current_company_id())
              and (select app.can('expenses', 'create'))
              and (not (select app.own_only('expenses')) or created_by = (select auth.uid())));
create policy expenses_update on public.expenses for update to authenticated
  using (company_id = (select app.current_company_id())
         and (select app.can('expenses', 'create'))
         and (not (select app.own_only('expenses')) or created_by = (select auth.uid())))
  with check (company_id = (select app.current_company_id())
              and (select app.can('expenses', 'create'))
              and (not (select app.own_only('expenses')) or created_by = (select auth.uid())));
create policy expenses_delete on public.expenses for delete to authenticated
  using (company_id = (select app.current_company_id())
         and (select app.can('expenses', 'create'))
         and (not (select app.own_only('expenses')) or created_by = (select auth.uid())));

-- attachments: any active user may add a file; only an admin may remove one.
alter table public.attachments enable row level security;
create policy attachments_read on public.attachments for select to authenticated
  using (company_id = (select app.current_company_id()));
create policy attachments_insert on public.attachments for insert to authenticated
  with check (company_id = (select app.current_company_id()) and uploaded_by = (select auth.uid()));
create policy attachments_delete on public.attachments for delete to authenticated
  using (company_id = (select app.current_company_id()) and (select app.can('admin', 'create')));
revoke update on public.attachments from authenticated;

-- The tables shared by all companies have rules of their own.

-- Other users with a place in the current company.
create or replace function app.shares_company(p_user uuid) returns boolean
language sql stable security definer set search_path = public, app as
$$
  select exists (select 1 from company_members m
                 where m.user_id = p_user and m.company_id = app.current_company_id())
$$;

-- The companies the signed-in user belongs to, for the company chooser.
create or replace function app.my_company_ids() returns setof uuid
language sql stable security definer set search_path = public, app as
$$
  select m.company_id
  from company_members m
  join companies c on c.id = m.company_id
  join users u on u.id = m.user_id
  where m.user_id = auth.uid() and m.is_active and u.is_active and c.status <> 'closed'
$$;

-- users: a person reads their own row and the people of the current company,
-- and may change their own name, phone and language. Rows are created by
-- functions.
alter table public.users enable row level security;
create policy users_read on public.users for select to authenticated
  using (id = (select auth.uid()) or app.shares_company(id));
create policy users_update on public.users for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));
revoke insert, update, delete, truncate on public.users from authenticated;
grant update (full_name, phone, language) on public.users to authenticated;

-- companies: a member reads the companies they belong to. An admin of the
-- current company may edit its profile, but never its status.
alter table public.companies enable row level security;
create policy companies_read on public.companies for select to authenticated
  using (id in (select app.my_company_ids()));
create policy companies_update on public.companies for update to authenticated
  using (id = (select app.current_company_id()) and (select app.can('admin', 'create')))
  with check (id = (select app.current_company_id()) and (select app.can('admin', 'create')));
revoke insert, update, delete, truncate on public.companies from authenticated;
grant update (legal_name, trade_name, address_line1, address_line2, city, state_code,
              pincode, phone, email, pan, cin, gst_registered, gstin, udyam_no,
              bank_name, bank_account_no, bank_ifsc, invoice_terms, logo_path)
  on public.companies to authenticated;

-- company_members: a person reads their own memberships and those of the
-- current company. An admin of the current company manages its members.
alter table public.company_members enable row level security;
create policy company_members_read on public.company_members for select to authenticated
  using (user_id = (select auth.uid()) or company_id = (select app.current_company_id()));
create policy company_members_insert on public.company_members for insert to authenticated
  with check (company_id = (select app.current_company_id()) and (select app.can('admin', 'create')));
create policy company_members_update on public.company_members for update to authenticated
  using (company_id = (select app.current_company_id()) and (select app.can('admin', 'create')))
  with check (company_id = (select app.current_company_id()) and (select app.can('admin', 'create')));
create policy company_members_delete on public.company_members for delete to authenticated
  using (company_id = (select app.current_company_id()) and (select app.can('admin', 'create')));

-- platform_staff: no rule at all, so no signed-in user can read or write it.
alter table public.platform_staff enable row level security;
revoke all on public.platform_staff from authenticated;

-- Nobody signs in anonymously.
revoke all on all tables in schema public from anon;

-- The helper schema is usable by signed-in users (policies call app.can).
-- Granted by name of role, not left to the "everyone" default, which a
-- hardened server takes away.
grant usage on schema app to authenticated, service_role;
grant execute on all functions in schema app to authenticated, service_role;
revoke execute on all functions in schema app from anon;

-- ---------------------------------------------------------------------------
-- 4. Self-check
-- ---------------------------------------------------------------------------
-- A function, so that every later migration that adds a table can end with
--   select app.self_check();
create or replace function app.self_check() returns void
language plpgsql as
$$
declare
  missing text;
begin
  select string_agg(c.relname, ', ') into missing
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity;
  if missing is not null then
    raise exception 'SELF_CHECK: row-level security is not enabled on: %', missing;
  end if;

  select string_agg(c.relname, ', ') into missing
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r'
    and c.relname not in ('audit_log','stock_ledger','party_ledger',
                          'stock_layers','stock_layer_issues','stock_balances')
    and not exists (select 1 from pg_trigger tg
                    where tg.tgrelid = c.oid and tg.tgname = 'trg_audit');
  if missing is not null then
    raise exception 'SELF_CHECK: audit trigger is missing on: %', missing;
  end if;

  -- Every table except the shared ones has a required company_id.
  select string_agg(c.relname, ', ') into missing
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r'
    and c.relname not in ('users','companies','platform_staff','audit_log')
    and not exists (select 1 from pg_attribute a
                    where a.attrelid = c.oid and a.attname = 'company_id'
                      and a.attnotnull and not a.attisdropped);
  if missing is not null then
    raise exception 'SELF_CHECK: company_id is missing on: %', missing;
  end if;

  -- Every link between two company tables carries the company.
  select string_agg(con.conrelid::regclass || '.' || con.conname, ', ') into missing
  from pg_constraint con
  join pg_class c on c.oid = con.conrelid
  join pg_namespace n on n.oid = c.relnamespace
  join pg_class p on p.oid = con.confrelid
  where n.nspname = 'public' and con.contype = 'f'
    and c.relname not in ('users','companies','platform_staff','audit_log')
    and p.relname not in ('users','companies','platform_staff','audit_log')
    and p.relnamespace = n.oid
    and not exists (select 1 from unnest(con.conkey) as k(attnum)
                    join pg_attribute a on a.attrelid = con.conrelid and a.attnum = k.attnum
                    where a.attname = 'company_id');
  if missing is not null then
    raise exception 'SELF_CHECK: these links do not carry the company: %', missing;
  end if;

  -- Every uniqueness rule on a company table is per company.
  select string_agg(i.indexrelid::regclass::text, ', ') into missing
  from pg_index i
  join pg_class c on c.oid = i.indrelid
  join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and i.indisunique
    and c.relname not in ('users','companies','platform_staff','audit_log')
    and not exists (select 1 from pg_attribute a
                    where a.attrelid = i.indrelid and a.attnum = any (i.indkey)
                      and a.attname = 'company_id')
    and not (i.indisprimary and i.indnatts = 1
             and exists (select 1 from pg_attribute a
                         where a.attrelid = i.indrelid and a.attnum = i.indkey[0]
                           and a.attname = 'id'));
  if missing is not null then
    raise exception 'SELF_CHECK: these uniqueness rules are not per company: %', missing;
  end if;

  -- A visitor who is not signed in holds no right on any table or view and
  -- can run no function of the API.
  select string_agg(distinct g.table_name, ', ') into missing
  from information_schema.role_table_grants g
  where g.table_schema = 'public' and g.grantee = 'anon';
  if missing is not null then
    raise exception 'SELF_CHECK: anon holds rights on: %', missing;
  end if;
  select string_agg(p.proname, ', ') into missing
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute');
  if missing is not null then
    raise exception 'SELF_CHECK: anon can run: %', missing;
  end if;

  -- A signed-in person can never empty a table: row rules do not cover TRUNCATE.
  select string_agg(distinct g.table_name, ', ') into missing
  from information_schema.role_table_grants g
  where g.table_schema = 'public' and g.grantee = 'authenticated'
    and g.privilege_type in ('TRUNCATE', 'REFERENCES', 'TRIGGER');
  if missing is not null then
    raise exception 'SELF_CHECK: authenticated holds TRUNCATE, REFERENCES or TRIGGER on: %', missing;
  end if;

  -- Every row rule on a company table tests the company.
  select string_agg(pol.tablename || '.' || pol.policyname, ', ') into missing
  from pg_policies pol
  where pol.schemaname = 'public'
    and pol.tablename not in ('users','companies','platform_staff')
    and coalesce(pol.qual, '') || coalesce(pol.with_check, '') not like '%current_company_id%';
  if missing is not null then
    raise exception 'SELF_CHECK: these row rules do not test the company: %', missing;
  end if;
end
$$;

-- Both helpers change or read the catalogue; a signed-in user has no use for them.
revoke execute on function app.company_pass() from public, anon, authenticated;
revoke execute on function app.self_check() from public, anon, authenticated;

select app.self_check();
