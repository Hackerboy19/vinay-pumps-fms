-- 0007 People (6 tables): attendance, piece work, advances, payroll.

-- ---------------------------------------------------------------------------
-- 50. attendance  (one row per employee per day)
-- ---------------------------------------------------------------------------
-- att_date is the date the shift started, so a night shift that crosses
-- midnight belongs to the day it began.
create table public.attendance (
  id          uuid primary key default gen_random_uuid(),
  employee_id uuid not null references public.employees(id),
  att_date    date not null,
  shift_id    uuid references public.shifts(id),
  status      text not null check (status in (
                'present','absent','half_day','paid_leave','unpaid_leave','weekly_off','holiday')),
  in_at       timestamptz,
  out_at      timestamptz,
  ot_hours    numeric(5,2) not null default 0 check (ot_hours between 0 and 16),
  ot_consent  boolean not null default false,   -- the worker agreed to the overtime
  remarks     text check (length(remarks) <= 500),
  unique (employee_id, att_date),
  check (out_at is null or in_at is not null),
  check (out_at is null or out_at > in_at),
  check (ot_hours = 0 or status in ('present','half_day','weekly_off','holiday'))
);
create index attendance_date_idx on public.attendance (att_date);
select app.add_stamps('public.attendance');

-- ---------------------------------------------------------------------------
-- 51. piece_work  (units made by piece-rate workers)
-- ---------------------------------------------------------------------------
create table public.piece_work (
  id          uuid primary key default gen_random_uuid(),
  employee_id uuid not null references public.employees(id),
  work_date   date not null,
  item_id     uuid references public.items(id),
  batch_id    uuid references public.production_batches(id),
  description text,
  qty         app.qty not null check (qty > 0),
  rate        app.rate not null check (rate >= 0),
  amount      app.amount generated always as (round(qty * rate, 2)) stored
);
create index piece_work_emp_idx on public.piece_work (employee_id, work_date);
select app.add_stamps('public.piece_work');

-- ---------------------------------------------------------------------------
-- 52. employee_advances
-- ---------------------------------------------------------------------------
create table public.employee_advances (
  id           uuid primary key default gen_random_uuid(),
  employee_id  uuid not null references public.employees(id),
  account_id   uuid not null references public.accounts(id),
  mode_id      uuid not null references public.payment_modes(id),
  amount       app.amount not null check (amount > 0),
  reference_no text check (length(reference_no) between 4 and 30),
  remarks      text check (length(remarks) <= 500)
);
select app.add_doc_columns('public.employee_advances');
select app.add_stamps('public.employee_advances');
create index employee_advances_emp_idx on public.employee_advances (employee_id, doc_date);

-- ---------------------------------------------------------------------------
-- 53. payroll_runs, 54. payroll_lines
-- ---------------------------------------------------------------------------
create table public.payroll_runs (
  id           uuid primary key default gen_random_uuid(),
  month        date not null unique check (extract(day from month) = 1),
  fy_id        uuid not null references public.financial_years(id),
  status       text not null default 'draft' check (status in ('draft','approved','paid')),
  generated_at timestamptz,
  generated_by uuid references public.users(id),
  approved_at  timestamptz,
  approved_by  uuid references public.users(id),
  notes        text check (length(notes) <= 500),
  check ((status = 'draft') = (approved_at is null))
);
select app.add_stamps('public.payroll_runs');

-- Written by the payroll function. Rates are frozen here, so a later rate
-- change cannot alter an old payslip.
create table public.payroll_lines (
  id                uuid primary key default gen_random_uuid(),
  run_id            uuid not null references public.payroll_runs(id) on delete cascade,
  employee_id       uuid not null references public.employees(id),
  pay_type          text not null check (pay_type in ('monthly','daily','piece_rate')),
  rate              app.amount not null check (rate >= 0),        -- rate on the last payable day
  days_in_month     smallint not null check (days_in_month between 28 and 31),
  payable_days      numeric(5,2) not null check (payable_days >= 0),
  present_days      numeric(5,2) not null default 0 check (present_days >= 0),
  half_days         numeric(5,2) not null default 0 check (half_days >= 0),
  paid_leave_days   numeric(5,2) not null default 0 check (paid_leave_days >= 0),
  unpaid_days       numeric(5,2) not null default 0 check (unpaid_days >= 0),
  units             app.qty not null default 0 check (units >= 0),
  ot_hours          numeric(6,2) not null default 0 check (ot_hours >= 0),
  ot_rate           app.amount not null default 0 check (ot_rate >= 0),
  basic_pay         app.amount not null default 0 check (basic_pay >= 0),
  ot_pay            app.amount not null default 0 check (ot_pay >= 0),
  other_earnings    app.amount not null default 0 check (other_earnings >= 0),
  gross_pay         app.amount generated always as (basic_pay + ot_pay + other_earnings) stored,
  advance_recovered app.amount not null default 0 check (advance_recovered >= 0),
  other_deductions  app.amount not null default 0 check (other_deductions >= 0),
  net_pay           app.amount generated always as
                      (basic_pay + ot_pay + other_earnings - advance_recovered - other_deductions) stored,
  remarks           text check (length(remarks) <= 500),
  unique (run_id, employee_id),
  check (payable_days <= days_in_month),
  check (advance_recovered + other_deductions <= basic_pay + ot_pay + other_earnings)
);
create index payroll_lines_emp_idx on public.payroll_lines (employee_id);
select app.add_stamps('public.payroll_lines');

-- ---------------------------------------------------------------------------
-- 55. salary_payments  (a payroll line can be paid in parts)
-- ---------------------------------------------------------------------------
create table public.salary_payments (
  id              uuid primary key default gen_random_uuid(),
  payroll_line_id uuid not null references public.payroll_lines(id),
  account_id      uuid not null references public.accounts(id),
  mode_id         uuid not null references public.payment_modes(id),
  amount          app.amount not null check (amount > 0),
  reference_no    text check (length(reference_no) between 4 and 30),
  remarks         text check (length(remarks) <= 500)
);
select app.add_doc_columns('public.salary_payments');
select app.add_stamps('public.salary_payments');
create index salary_payments_line_idx on public.salary_payments (payroll_line_id);

-- ---------------------------------------------------------------------------
-- Attendance and piece work cannot change once that month's payroll is approved.
-- ---------------------------------------------------------------------------
create or replace function app.guard_payroll_month() returns trigger
language plpgsql security definer set search_path = public, app as
$$
declare
  v_col text := tg_argv[0];
  v_new date;
  v_old date;
begin
  if app.is_posting() then
    return coalesce(new, old);
  end if;
  if tg_op <> 'DELETE' then v_new := (to_jsonb(new) ->> v_col)::date; end if;
  if tg_op <> 'INSERT' then v_old := (to_jsonb(old) ->> v_col)::date; end if;
  if exists (
    select 1 from public.payroll_runs r
    where r.company_id = (to_jsonb(coalesce(new, old)) ->> 'company_id')::uuid
      and r.status <> 'draft'
      and r.month in (date_trunc('month', v_new)::date, date_trunc('month', v_old)::date)
  ) then
    raise exception 'PAYROLL_LOCKED: payroll for that month is approved; pay the correction as an arrear';
  end if;
  return coalesce(new, old);
end
$$;

create trigger trg_guard_payroll_month before insert or update or delete on public.attendance
  for each row execute function app.guard_payroll_month('att_date');
create trigger trg_guard_payroll_month before insert or update or delete on public.piece_work
  for each row execute function app.guard_payroll_month('work_date');
