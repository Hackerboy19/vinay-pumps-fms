-- 0009 Guards, audit trail and row-level security.
--
--   1. Append-only guards on the ledgers
--   2. Audit trigger on every table that can be edited
--   3. Row-level security on every table, driven by role_permissions
--   4. A self-check that fails the migration if any table was missed
--
-- When a later migration adds a table, add it to the map in section 3 and
-- attach app.audit() to it. The self-check at the end must still pass.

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
  perform app.assert_period_open(v_date);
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
  insert into audit_log (user_id, table_name, row_id, action, old_values, new_values)
  values (
    (select u.id from users u where u.id = auth.uid()),
    tg_table_name,
    coalesce(coalesce(v_new, v_old) ->> 'id',
             coalesce(v_new, v_old) ->> 'key',
             ''),
    lower(tg_op), v_old, v_new);
  return coalesce(new, old);
end
$$;

-- Records a business action (post, cancel, approve ...) from a posting function.
create or replace function app.log_action(
  p_table text, p_row_id uuid, p_action text, p_reason text default null,
  p_details jsonb default null) returns void
language sql security definer set search_path = public, app as
$$
  insert into audit_log (user_id, table_name, row_id, action, new_values, reason)
  values ((select u.id from users u where u.id = auth.uid()),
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
-- read_module  'all'  = every active signed-in user may read
--              module = users whose role can view that module
-- write_module null   = no direct writes (posting functions only)
--              module = users whose role can create in that module
do $$
declare
  m record;
begin
  for m in
    select * from (values
      -- setup and control
      ('roles',                  'all',               'admin'),
      ('users',                  'all',               'admin'),
      ('role_permissions',       'all',               'admin'),
      ('company',                'all',               'admin'),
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
           using (app.is_active_user())',
        m.tbl || '_read', m.tbl);
    else
      execute format(
        'create policy %I on public.%I for select to authenticated
           using (app.can(%L, ''view''))',
        m.tbl || '_read', m.tbl, m.read_module);
    end if;
    if m.write_module is not null then
      execute format(
        'create policy %I on public.%I for insert to authenticated
           with check (app.can(%L, ''create''))',
        m.tbl || '_insert', m.tbl, m.write_module);
      execute format(
        'create policy %I on public.%I for update to authenticated
           using (app.can(%L, ''create'')) with check (app.can(%L, ''create''))',
        m.tbl || '_update', m.tbl, m.write_module, m.write_module);
      execute format(
        'create policy %I on public.%I for delete to authenticated
           using (app.can(%L, ''create''))',
        m.tbl || '_delete', m.tbl, m.write_module);
    else
      execute format(
        'revoke insert, update, delete, truncate on public.%I from authenticated', m.tbl);
    end if;
  end loop;
end $$;

-- expenses: a role limited to its own entries sees and edits only those.
alter table public.expenses enable row level security;
create policy expenses_read on public.expenses for select to authenticated
  using (app.can('expenses', 'view')
         and (not app.own_only('expenses') or created_by = auth.uid()));
create policy expenses_insert on public.expenses for insert to authenticated
  with check (app.can('expenses', 'create')
              and (not app.own_only('expenses') or created_by = auth.uid()));
create policy expenses_update on public.expenses for update to authenticated
  using (app.can('expenses', 'create')
         and (not app.own_only('expenses') or created_by = auth.uid()))
  with check (app.can('expenses', 'create')
              and (not app.own_only('expenses') or created_by = auth.uid()));
create policy expenses_delete on public.expenses for delete to authenticated
  using (app.can('expenses', 'create')
         and (not app.own_only('expenses') or created_by = auth.uid()));

-- attachments: any active user may add a file; only an admin may remove one.
alter table public.attachments enable row level security;
create policy attachments_read on public.attachments for select to authenticated
  using (app.is_active_user());
create policy attachments_insert on public.attachments for insert to authenticated
  with check (uploaded_by = auth.uid());
create policy attachments_delete on public.attachments for delete to authenticated
  using (app.can('admin', 'create'));
revoke update on public.attachments from authenticated;

-- Nobody signs in anonymously.
revoke all on all tables in schema public from anon;

-- The helper schema is usable by signed-in users (policies call app.can).
grant usage on schema app to authenticated, service_role;
grant execute on all functions in schema app to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 4. Self-check
-- ---------------------------------------------------------------------------
do $$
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
end $$;
