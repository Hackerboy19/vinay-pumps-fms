#!/usr/bin/env bash
# Edge case 2: twenty invoices posted at the same moment must take twenty
# different, consecutive numbers. Run after tests/local/run.sh.
set -euo pipefail

DB="${VP_TEST_DB:-vp_test}"
PSQL="psql -X -q -At -v ON_ERROR_STOP=1 -d $DB"
N=20

$PSQL <<'SQL'
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', false);
insert into public.sales_invoices (id, bill_type, customer_id, doc_date, remarks)
select gen_random_uuid(), 'gst', '10000000-0000-0000-0000-000000000001', '2026-12-15', 'concurrency'
from generate_series(1, 20);
insert into public.sales_invoice_lines (invoice_id, line_no, item_id, qty, unit_id, rate)
select i.id, 1, '20000000-0000-0000-0000-000000000001', 1, u.id, 10000
from public.sales_invoices i, public.units u
where i.remarks = 'concurrency' and u.code = 'NOS';
SQL

BEFORE=$($PSQL -c "select next_no from number_series s join financial_years f on f.id = s.fy_id where s.doc_type = 'gst_invoice' and f.label = '2026-27'")

for id in $($PSQL -c "select id from public.sales_invoices where remarks = 'concurrency' and status = 'draft'"); do
  $PSQL -c "select public.post_sales_invoice('$id')" >/dev/null &
done
wait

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
  from public.sales_invoices where remarks = 'concurrency' and status = 'posted';
  assert n_posted = $N, format('posted %s of $N', n_posted);
  assert n_distinct = $N, 'duplicate numbers issued';
  assert lo = $BEFORE and hi = $BEFORE + $N - 1, format('gap in numbers: %s to %s', lo, hi);
  assert (select count(*) from public.v_health_check) = 0, 'health check failed';
end \$\$;
SQL

echo "concurrency test passed: $N invoices, numbers $BEFORE to $((BEFORE + N - 1)), no duplicate, no gap"
