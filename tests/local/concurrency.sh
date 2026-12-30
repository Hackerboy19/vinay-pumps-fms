#!/usr/bin/env bash
# Edge case 2: invoices posted at the same moment must take different,
# consecutive numbers, and two companies posting at the same moment must not
# disturb each other's numbering. Twenty invoices in each of the two test
# companies are posted at once, each by that company's own signed-in Owner.
# Run after tests/local/run.sh.
set -euo pipefail

DB="${VP_TEST_DB:-vp_test}"
PSQL="psql -X -q -At -v ON_ERROR_STOP=1 -d $DB"
N=20

COMPANY_A='a0000000-0000-0000-0000-00000000000a'
COMPANY_B='b0000000-0000-0000-0000-00000000000b'
OWNER_A='00000000-0000-0000-0000-000000000001'
OWNER_B='00000000-0000-0000-0000-000000000003'

# The two settings a real request carries: who is signed in, and which company.
act_as() {
  echo "select set_config('request.jwt.claim.sub', '$1', false), set_config('request.headers', '{\"x-company-id\":\"$2\"}', false)"
}

# $1 owner, $2 company, $3 customer, $4 item
make_drafts() {
  $PSQL >/dev/null <<SQL
$(act_as "$1" "$2");
insert into public.sales_invoices (id, bill_type, customer_id, doc_date, remarks)
select gen_random_uuid(), 'gst', '$3', '2026-12-15', 'concurrency'
from generate_series(1, $N);
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select i.id, 1, '$4', 1, u.id, 10000
from public.sales_invoices i
join public.units u on u.company_id = i.company_id and u.code = 'NOS'
where i.remarks = 'concurrency' and i.company_id = '$2';
SQL
}

next_no() {
  $PSQL -c "select s.next_no from number_series s join financial_years f on f.id = s.fy_id
            where s.company_id = '$1' and s.doc_type = 'gst_invoice' and f.label = '2026-27'"
}

drafts() {
  $PSQL -c "select id from public.sales_invoices
            where company_id = '$1' and remarks = 'concurrency' and status = 'draft'"
}

make_drafts "$OWNER_A" "$COMPANY_A" '10000000-0000-0000-0000-000000000001' '20000000-0000-0000-0000-000000000001'
make_drafts "$OWNER_B" "$COMPANY_B" '1b000000-0000-0000-0000-000000000001' '2b000000-0000-0000-0000-000000000001'

BEFORE_A=$(next_no "$COMPANY_A")
BEFORE_B=$(next_no "$COMPANY_B")

pids=()
for id in $(drafts "$COMPANY_A"); do
  $PSQL -c "$(act_as "$OWNER_A" "$COMPANY_A")" -c "select public.post_sales_invoice('$id')" >/dev/null &
  pids+=($!)
done
for id in $(drafts "$COMPANY_B"); do
  $PSQL -c "$(act_as "$OWNER_B" "$COMPANY_B")" -c "select public.post_sales_invoice('$id')" >/dev/null &
  pids+=($!)
done
failed=0
for pid in "${pids[@]}"; do
  wait "$pid" || failed=$((failed + 1))
done
if [ "$failed" -ne 0 ]; then
  echo "$failed postings failed" >&2
  exit 1
fi

check() {
  $PSQL <<SQL
do \$\$
declare
  n_posted   integer;
  n_distinct integer;
  lo         integer;
  hi         integer;
begin
  select count(*), count(distinct doc_no),
         min(right(doc_no, 4)::integer), max(right(doc_no, 4)::integer)
  into n_posted, n_distinct, lo, hi
  from public.sales_invoices
  where company_id = '$1' and remarks = 'concurrency' and status = 'posted';
  assert n_posted = $N, format('company $1 posted %s of $N', n_posted);
  assert n_distinct = $N, 'duplicate numbers issued in company $1';
  assert lo = $2 and hi = $2 + $N - 1, format('gap in numbers in company $1: %s to %s', lo, hi);
  assert (select count(*) from public.party_ledger l
          join public.sales_invoices i on i.id = l.source_id
          where i.remarks = 'concurrency' and l.company_id <> i.company_id) = 0,
         'a ledger row landed in the wrong company';
end \$\$;
SQL
}

check "$COMPANY_A" "$BEFORE_A"
check "$COMPANY_B" "$BEFORE_B"

$PSQL -c "do \$\$ begin assert (select count(*) from public.v_health_check) = 0, 'health check failed'; end \$\$"

echo "concurrency test passed: $N invoices in each of two companies posted at once;" \
     "A took numbers $BEFORE_A to $((BEFORE_A + N - 1)), B took $BEFORE_B to $((BEFORE_B + N - 1)); no duplicate, no gap"
