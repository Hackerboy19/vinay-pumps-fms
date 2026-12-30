#!/usr/bin/env bash
# Breaks the separation of companies on purpose, one fault at a time, and
# checks that the smoke and separation tests fail each time.
#
# A test that cannot fail proves nothing. Each fault below removes one of the
# protections described in docs/07-companies.md; if the tests still pass with
# it in place, the tests have a hole and this script exits with an error.
#
# It works in its own scratch database, so it does not disturb vp_test.
#
#   PGUSER=postgres ./tests/local/faults.sh
set -uo pipefail

DB="${VP_TEST_DB:-vp_test}_faults"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PSQL="psql -X -q -v ON_ERROR_STOP=1"

rebuild() {
  $PSQL -d postgres -c "drop database if exists ${DB}" -c "create database ${DB}" || return 1
  $PSQL -d "$DB" -v platform_grants="${VP_PLATFORM_GRANTS:-none}" -f "$ROOT/tests/local/00_auth_stub.sql" || return 1
  for f in "$ROOT"/supabase/migrations/*.sql; do
    $PSQL -d "$DB" -o /dev/null -f "$f" || return 1
  done
}

missed=0

# $1 what the fault is, $2 the SQL that puts it in place
fault() {
  if ! rebuild >/dev/null 2>&1; then
    echo "could not rebuild the scratch database" >&2
    exit 2
  fi
  if ! $PSQL -d "$DB" -c "$2" >/dev/null 2>&1; then
    echo "could not apply the fault: $1" >&2
    exit 2
  fi
  local out
  out=$($PSQL -d "$DB" -f "$ROOT/tests/local/smoke.sql" 2>&1)
  if echo "$out" | grep -q "smoke test passed"; then
    echo "NOT CAUGHT  $1"
    missed=$((missed + 1))
  else
    echo "caught      $1"
    echo "            $(echo "$out" | grep -m1 ERROR | sed 's/^psql:[^ ]*tests\/local\///' | cut -c1-150)"
  fi
}

fault "a row rule that does not test the company" "
  drop policy sales_invoices_read on public.sales_invoices;
  create policy sales_invoices_read on public.sales_invoices for select to authenticated
    using ((select app.can('sales', 'view')));"

fault "membership of the named company is not checked" "
  create or replace function app.current_company_id() returns uuid
  language sql stable security definer set search_path = public, app as
  'select app.requested_company()';"

fault "a link that does not carry the company" "
  alter table public.sales_invoice_lines drop constraint sales_invoice_lines_item_id_fkey;
  alter table public.sales_invoice_lines add constraint sales_invoice_lines_item_id_fkey
    foreign key (item_id) references public.items(id);"

fault "a code that must be unique across all companies" "
  alter table public.parties drop constraint parties_code_key;
  alter table public.parties add constraint parties_code_key unique (code);"

fault "posting functions and ledger guards do not test the company" "
  create or replace function app.in_company(p_company uuid) returns boolean
  language sql stable as 'select true';"

fault "a view-only company can still write" "
  create or replace function app.can(p_module text, p_action text) returns boolean
  language sql stable security definer set search_path = public, app as
  \$f\$
    select coalesce((
      select case p_action
               when 'view'    then rp.can_view
               when 'create'  then rp.can_create
               when 'approve' then rp.can_approve
               when 'cancel'  then rp.can_cancel
             end
      from company_members m
      join role_permissions rp on rp.role_id = m.role_id
      join company_modules cm
        on cm.company_id = m.company_id and cm.module = rp.module and cm.is_on
      where m.user_id = auth.uid()
        and m.company_id = app.current_company_id()
        and rp.module = p_module
    ), false)
  \$f\$;"

fault "one company's approved payroll locks every company's attendance" "
  create or replace function app.guard_payroll_month() returns trigger
  language plpgsql security definer set search_path = public, app as
  \$f\$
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
      where r.status <> 'draft'
        and r.month in (date_trunc('month', v_new)::date, date_trunc('month', v_old)::date)
    ) then
      raise exception 'PAYROLL_LOCKED: payroll for that month is approved';
    end if;
    return coalesce(new, old);
  end
  \$f\$;"

fault "a module switched off is still usable" "
  create or replace function app.can(p_module text, p_action text) returns boolean
  language sql stable security definer set search_path = public, app as
  \$f\$
    select coalesce((
      select case p_action
               when 'view'    then rp.can_view
               when 'create'  then rp.can_create  and c.status <> 'read_only'
               when 'approve' then rp.can_approve and c.status <> 'read_only'
               when 'cancel'  then rp.can_cancel  and c.status <> 'read_only'
             end
      from company_members m
      join companies c on c.id = m.company_id
      join role_permissions rp on rp.role_id = m.role_id
      where m.user_id = auth.uid()
        and m.company_id = app.current_company_id()
        and rp.module = p_module
    ), false)
  \$f\$;"

$PSQL -d postgres -c "drop database if exists ${DB}" >/dev/null 2>&1

if [ "$missed" -ne 0 ]; then
  echo "$missed fault(s) were not caught by the tests" >&2
  exit 1
fi
echo "faults test passed: every deliberate fault made the tests fail"
