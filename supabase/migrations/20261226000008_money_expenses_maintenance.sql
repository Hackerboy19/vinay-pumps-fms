-- 0008 Money, expenses and maintenance (8 tables).
--
-- Sign convention of the party ledger
--   debit   the party owes us more, or we owe the party less
--   credit  the party owes us less, or we owe the party more
--   balance = sum(debit) - sum(credit)
--             above zero: receivable from the party
--             below zero: payable to the party

-- ---------------------------------------------------------------------------
-- 56. party_ledger  (insert-only; written only by posting functions)
-- ---------------------------------------------------------------------------
create table public.party_ledger (
  id           uuid primary key default gen_random_uuid(),
  seq          bigint generated always as identity unique,
  txn_date     date not null,
  party_id     uuid not null references public.parties(id),
  debit        app.amount not null default 0 check (debit >= 0),
  credit       app.amount not null default 0 check (credit >= 0),
  txn_type     text not null check (txn_type in (
                 'opening','invoice','receipt','customer_refund','sales_return',
                 'bill','payment','supplier_refund','purchase_return',
                 'cheque_bounce','write_off')),
  source_table text not null,
  source_id    uuid not null,
  narration    text,
  is_reversal  boolean not null default false,
  reverses_id  uuid references public.party_ledger(id),
  created_at   timestamptz not null default now(),
  created_by   uuid default app.uid() references public.users(id),
  check ((debit > 0) <> (credit > 0)),                 -- exactly one side
  check (is_reversal = (reverses_id is not null))
);
create unique index party_ledger_reversed_once_uq
  on public.party_ledger (reverses_id) where reverses_id is not null;
create index party_ledger_party_idx on public.party_ledger (party_id, txn_date, seq);
create index party_ledger_source_idx on public.party_ledger (source_table, source_id);

-- ---------------------------------------------------------------------------
-- 57. cash_ledger  (insert-only, except the two reconciliation columns)
-- ---------------------------------------------------------------------------
create table public.cash_ledger (
  id            uuid primary key default gen_random_uuid(),
  seq           bigint generated always as identity unique,
  txn_date      date not null,
  account_id    uuid not null references public.accounts(id),
  money_in      app.amount not null default 0 check (money_in >= 0),
  money_out     app.amount not null default 0 check (money_out >= 0),
  txn_type      text not null check (txn_type in (
                  'opening','customer_receipt','customer_refund',
                  'supplier_payment','supplier_refund',
                  'expense','salary','advance','transfer','other')),
  source_table  text not null,
  source_id     uuid not null,
  mode_id       uuid references public.payment_modes(id),
  reference_no  text,
  description   text,
  reconciled_on date,           -- may be set later by bank reconciliation
  statement_ref text,           -- may be set later by bank reconciliation
  is_reversal   boolean not null default false,
  reverses_id   uuid references public.cash_ledger(id),
  created_at    timestamptz not null default now(),
  created_by    uuid default app.uid() references public.users(id),
  check ((money_in > 0) <> (money_out > 0)),           -- exactly one side
  check (is_reversal = (reverses_id is not null))
);
create unique index cash_ledger_reversed_once_uq
  on public.cash_ledger (reverses_id) where reverses_id is not null;
create index cash_ledger_account_idx on public.cash_ledger (account_id, txn_date, seq);
create index cash_ledger_source_idx on public.cash_ledger (source_table, source_id);
create index cash_ledger_ref_idx on public.cash_ledger (account_id, reference_no);

-- ---------------------------------------------------------------------------
-- 58. account_transfers  (cash deposited, withdrawn or moved)
-- ---------------------------------------------------------------------------
create table public.account_transfers (
  id              uuid primary key default gen_random_uuid(),
  from_account_id uuid not null references public.accounts(id),
  to_account_id   uuid not null references public.accounts(id),
  amount          app.amount not null check (amount > 0),
  reference_no    text check (length(reference_no) between 4 and 30),
  remarks         text check (length(remarks) <= 500),
  check (from_account_id <> to_account_id)
);
select app.add_doc_columns('public.account_transfers');
select app.add_stamps('public.account_transfers');

-- ---------------------------------------------------------------------------
-- 59. other_cash_entries  (capital, loans, drawings, interest, bank charges)
-- ---------------------------------------------------------------------------
create table public.other_cash_entries (
  id           uuid primary key default gen_random_uuid(),
  account_id   uuid not null references public.accounts(id),
  direction    text not null check (direction in ('in','out')),
  amount       app.amount not null check (amount > 0),
  head         text not null check (head in (
                 'capital','drawings','loan_received','loan_repaid',
                 'interest','bank_charges','other')),
  mode_id      uuid references public.payment_modes(id),
  reference_no text check (length(reference_no) between 4 and 30),
  remarks      text check (length(remarks) <= 500)
);
select app.add_doc_columns('public.other_cash_entries');
select app.add_stamps('public.other_cash_entries');

-- ---------------------------------------------------------------------------
-- 60. maintenance_jobs, 61. maintenance_schedules
-- ---------------------------------------------------------------------------
-- A maintenance job records cost and downtime. It posts nothing to the cash
-- ledger itself: paying for it creates an expense voucher linked to the job.
create table public.maintenance_jobs (
  id             uuid primary key default gen_random_uuid(),
  doc_no         text unique check (length(doc_no) <= 16 and doc_no ~ '^[A-Z0-9/-]+$'),
  doc_date       date not null,                      -- reported on
  fy_id          uuid not null references public.financial_years(id),
  machine_id     uuid not null references public.machines(id),
  job_type       text not null check (job_type in ('breakdown','preventive','planned')),
  job_status     text not null default 'open'
                 check (job_status in ('planned','open','in_progress','completed','cancelled')),
  complaint      text not null check (btrim(complaint) <> '' and length(complaint) <= 500),
  work_done      text check (length(work_done) <= 1000),
  provider_id    uuid references public.parties(id),
  parts_cost     app.amount not null default 0 check (parts_cost >= 0),
  labour_cost    app.amount not null default 0 check (labour_cost >= 0),
  total_cost     app.amount generated always as (parts_cost + labour_cost) stored,
  downtime_hours numeric(7,2) not null default 0 check (downtime_hours >= 0),
  started_at     timestamptz,
  completed_at   timestamptz,
  next_due_date  date,
  remarks        text check (length(remarks) <= 500),
  check (completed_at is null or started_at is null or completed_at >= started_at),
  check ((job_status = 'completed') = (completed_at is not null))
);
select app.add_stamps('public.maintenance_jobs');
select app.add_party_role_check('public.maintenance_jobs', 'provider_id', 'is_service_provider');
create trigger trg_set_fy before insert or update of doc_date on public.maintenance_jobs
  for each row execute function app.set_fy();
create index maintenance_jobs_machine_idx on public.maintenance_jobs (machine_id, doc_date);

create table public.maintenance_schedules (
  id            uuid primary key default gen_random_uuid(),
  machine_id    uuid not null references public.machines(id),
  task          text not null check (btrim(task) <> ''),
  interval_days integer not null check (interval_days > 0),
  last_done_on  date,
  next_due_on   date,
  is_active     boolean not null default true,
  unique (machine_id, task)
);
select app.add_stamps('public.maintenance_schedules');

-- ---------------------------------------------------------------------------
-- 62. cash_day_closes  (the Daily Expenses page's "Close day and count cash")
-- ---------------------------------------------------------------------------
create table public.cash_day_closes (
  id              uuid primary key default gen_random_uuid(),
  close_date      date not null,
  account_id      uuid not null references public.accounts(id),   -- a cash account
  system_balance  app.amount not null,
  counted_balance app.amount not null check (counted_balance >= 0),
  difference      app.amount generated always as (counted_balance - system_balance) stored,
  reason          text check (length(reason) <= 500),
  closed_at       timestamptz not null default now(),
  closed_by       uuid default app.uid() references public.users(id),
  unique (close_date, account_id),
  check (counted_balance = system_balance or btrim(coalesce(reason, '')) <> '')
);

-- ---------------------------------------------------------------------------
-- 63. expenses  (daily expense vouchers)
-- ---------------------------------------------------------------------------
create table public.expenses (
  id                 uuid primary key default gen_random_uuid(),
  category_id        uuid not null references public.expense_categories(id),
  description        text not null check (btrim(description) <> '' and length(description) <= 500),
  paid_to            text check (length(paid_to) <= 120),
  party_id           uuid references public.parties(id),
  employee_id        uuid references public.employees(id),
  maintenance_job_id uuid references public.maintenance_jobs(id),
  amount             app.amount not null check (amount > 0),
  account_id         uuid not null references public.accounts(id),
  mode_id            uuid not null references public.payment_modes(id),
  reference_no       text check (length(reference_no) between 4 and 30),
  approval_status    text not null default 'not_required'
                     check (approval_status in ('not_required','pending','approved','rejected')),
  approved_by        uuid references public.users(id),
  approved_at        timestamptz,
  reject_reason      text check (length(reject_reason) <= 500),
  remarks            text check (length(remarks) <= 500),
  check ((approval_status in ('approved','rejected')) = (approved_at is not null)),
  check (approval_status <> 'rejected' or btrim(coalesce(reject_reason, '')) <> '')
);
select app.add_doc_columns('public.expenses');
select app.add_stamps('public.expenses');
create index expenses_date_idx on public.expenses (doc_date, category_id);
create index expenses_job_idx on public.expenses (maintenance_job_id);
-- A rejected or still-pending voucher can never be posted.
alter table public.expenses
  add check (status <> 'posted' or approval_status in ('not_required','approved'));
