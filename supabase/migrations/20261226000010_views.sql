-- 0010 Views. Every balance and report reads the ledgers through these.
-- All views run with the caller's rights, so row-level security applies: a
-- signed-in user sees the current company's rows only. Every view also carries
-- company_id, so a job that runs as the service role (which sees all
-- companies) can tell them apart and must filter on it.

-- ---------------------------------------------------------------------------
-- Party balance: above zero = receivable, below zero = payable.
-- ---------------------------------------------------------------------------
create view public.v_party_balances with (security_invoker = true) as
select p.company_id,
       p.id   as party_id,
       p.code,
       p.name,
       coalesce(sum(l.debit), 0) - coalesce(sum(l.credit), 0) as balance
from public.parties p
left join public.party_ledger l on l.party_id = p.id
group by p.company_id, p.id, p.code, p.name;

-- ---------------------------------------------------------------------------
-- Invoice outstanding = grand total - credit notes - receipt allocations - written off.
-- Posting rules keep this at zero or above.
-- ---------------------------------------------------------------------------
create view public.v_invoice_outstanding with (security_invoker = true) as
select i.company_id,
       i.id            as invoice_id,
       i.doc_no,
       i.doc_date,
       i.due_date,
       i.customer_id,
       i.bill_type,
       i.grand_total,
       coalesce(r.returned, 0)  as returned,
       coalesce(a.received, 0)  as received,
       i.written_off,
       i.grand_total - coalesce(r.returned, 0) - coalesce(a.received, 0) - i.written_off as outstanding,
       case
         when i.grand_total - coalesce(r.returned, 0) - coalesce(a.received, 0) - i.written_off = 0 then 'paid'
         when coalesce(a.received, 0) + coalesce(r.returned, 0) + i.written_off = 0 then 'unpaid'
         else 'part_paid'
       end as payment_status,
       case
         when i.due_date is not null
          and i.grand_total - coalesce(r.returned, 0) - coalesce(a.received, 0) - i.written_off > 0
          and app.today() > i.due_date
         then app.today() - i.due_date
         else 0
       end as overdue_days
from public.sales_invoices i
left join lateral (
  select sum(sr.grand_total) as returned
  from public.sales_returns sr
  where sr.invoice_id = i.id and sr.status = 'posted'
) r on true
left join lateral (
  select sum(ra.amount) as received
  from public.receipt_allocations ra
  where ra.invoice_id = i.id
) a on true
where i.status = 'posted';

-- Unallocated part of each posted receipt: this is the customer's credit.
create view public.v_receipt_unallocated with (security_invoker = true) as
select c.company_id,
       c.id as receipt_id,
       c.doc_no,
       c.doc_date,
       c.customer_id,
       c.amount,
       coalesce(a.allocated, 0) as allocated,
       coalesce(f.refunded, 0)  as refunded,
       c.amount - coalesce(a.allocated, 0) - coalesce(f.refunded, 0) as unallocated
from public.customer_receipts c
left join lateral (
  select sum(ra.amount) as allocated
  from public.receipt_allocations ra
  where ra.receipt_id = c.id
) a on true
left join lateral (
  select sum(rf.amount) as refunded
  from public.customer_receipts rf
  where rf.refund_of_id = c.id and rf.status = 'posted'
) f on true
where c.status = 'posted'
  and c.kind = 'receipt'
  and c.cheque_status is distinct from 'bounced';

-- ---------------------------------------------------------------------------
-- Bill outstanding = grand total - debit notes - payment allocations - written off.
-- ---------------------------------------------------------------------------
create view public.v_bill_outstanding with (security_invoker = true) as
select b.company_id,
       b.id               as bill_id,
       b.doc_no,
       b.supplier_bill_no,
       b.doc_date,
       b.due_date,
       b.supplier_id,
       b.grand_total,
       coalesce(r.returned, 0) as returned,
       coalesce(a.paid, 0)     as paid,
       b.written_off,
       b.grand_total - coalesce(r.returned, 0) - coalesce(a.paid, 0) - b.written_off as outstanding,
       case
         when b.grand_total - coalesce(r.returned, 0) - coalesce(a.paid, 0) - b.written_off = 0 then 'paid'
         when coalesce(a.paid, 0) + coalesce(r.returned, 0) + b.written_off = 0 then 'unpaid'
         else 'part_paid'
       end as payment_status,
       case
         when b.due_date is not null
          and b.grand_total - coalesce(r.returned, 0) - coalesce(a.paid, 0) - b.written_off > 0
          and app.today() > b.due_date
         then app.today() - b.due_date
         else 0
       end as overdue_days
from public.purchase_bills b
left join lateral (
  select sum(pr.grand_total) as returned
  from public.purchase_returns pr
  where pr.bill_id = b.id and pr.status = 'posted'
) r on true
left join lateral (
  select sum(pa.amount) as paid
  from public.payment_allocations pa
  where pa.bill_id = b.id
) a on true
where b.status = 'posted';

create view public.v_payment_unallocated with (security_invoker = true) as
select s.company_id,
       s.id as payment_id,
       s.doc_no,
       s.doc_date,
       s.supplier_id,
       s.amount,
       coalesce(a.allocated, 0) as allocated,
       coalesce(f.refunded, 0)  as refunded,
       s.amount - coalesce(a.allocated, 0) - coalesce(f.refunded, 0) as unallocated
from public.supplier_payments s
left join lateral (
  select sum(pa.amount) as allocated
  from public.payment_allocations pa
  where pa.payment_id = s.id
) a on true
left join lateral (
  select sum(rf.amount) as refunded
  from public.supplier_payments rf
  where rf.refund_of_id = s.id and rf.status = 'posted'
) f on true
where s.status = 'posted' and s.kind = 'payment';

-- ---------------------------------------------------------------------------
-- Cash and bank balance per account.
-- ---------------------------------------------------------------------------
create view public.v_account_balances with (security_invoker = true) as
select a.company_id,
       a.id   as account_id,
       a.name,
       a.type,
       coalesce(sum(l.money_in), 0) - coalesce(sum(l.money_out), 0) as balance
from public.accounts a
left join public.cash_ledger l on l.account_id = a.id
group by a.company_id, a.id, a.name, a.type;

-- ---------------------------------------------------------------------------
-- Stock on hand, with value at first-in-first-out cost.
-- ---------------------------------------------------------------------------
create view public.v_stock_on_hand with (security_invoker = true) as
select b.company_id,
       b.item_id,
       i.code       as item_code,
       i.name       as item_name,
       i.item_type,
       b.location_id,
       l.name       as location_name,
       b.qty_on_hand,
       u.code       as unit_code,
       b.value,
       i.reorder_level,
       (i.reorder_level is not null and b.qty_on_hand <= i.reorder_level) as below_reorder
from public.stock_balances b
join public.items i     on i.id = b.item_id
join public.units u     on u.id = i.unit_id
join public.locations l on l.id = b.location_id;

-- ---------------------------------------------------------------------------
-- GST registers (GST bills only; credit and debit notes appear as negatives).
-- ---------------------------------------------------------------------------
create view public.v_gst_sales_register with (security_invoker = true) as
select i.company_id,
       'invoice'::text      as doc_kind,
       i.id                 as doc_id,
       i.doc_no,
       i.doc_date,
       i.customer_id,
       i.bill_to_name       as party_name,
       i.bill_to_gstin      as party_gstin,
       i.place_of_supply,
       i.is_interstate,
       l.hsn_code,
       l.gst_rate,
       l.qty,
       l.taxable_value,
       l.cgst_amount,
       l.sgst_amount,
       l.igst_amount,
       l.line_total
from public.sales_invoices i
join public.sales_invoice_lines l on l.invoice_id = i.id
where i.status = 'posted' and i.bill_type = 'gst'
union all
select r.company_id,
       'credit_note',
       r.id,
       r.doc_no,
       r.doc_date,
       r.customer_id,
       p.name,
       p.gstin,
       i.place_of_supply,
       r.is_interstate,
       it.hsn_code,
       l.gst_rate,
       -l.qty,
       -l.taxable_value,
       -l.cgst_amount,
       -l.sgst_amount,
       -l.igst_amount,
       -l.line_total
from public.sales_returns r
join public.sales_return_lines l on l.return_id = r.id
join public.items it             on it.id = l.item_id
join public.parties p            on p.id = r.customer_id
left join public.sales_invoices i on i.id = r.invoice_id
where r.status = 'posted' and r.bill_type = 'gst';

create view public.v_gst_purchase_register with (security_invoker = true) as
select b.company_id,
       'bill'::text        as doc_kind,
       b.id                as doc_id,
       b.doc_no,
       b.supplier_bill_no,
       b.doc_date,
       b.supplier_id,
       p.name              as party_name,
       b.supplier_gstin    as party_gstin,
       b.is_interstate,
       l.hsn_code,
       l.gst_rate,
       l.itc_eligible,
       l.taxable_value,
       l.cgst_amount,
       l.sgst_amount,
       l.igst_amount,
       l.line_total
from public.purchase_bills b
join public.purchase_bill_lines l on l.bill_id = b.id
join public.parties p             on p.id = b.supplier_id
where b.status = 'posted' and b.has_gst
union all
select r.company_id,
       'debit_note',
       r.id,
       r.doc_no,
       b.supplier_bill_no,
       r.doc_date,
       r.supplier_id,
       p.name,
       p.gstin,
       r.is_interstate,
       it.hsn_code,
       l.gst_rate,
       true,
       -l.taxable_value,
       -l.cgst_amount,
       -l.sgst_amount,
       -l.igst_amount,
       -l.line_total
from public.purchase_returns r
join public.purchase_return_lines l on l.return_id = r.id
join public.items it                on it.id = l.item_id
join public.parties p               on p.id = r.supplier_id
left join public.purchase_bills b   on b.id = r.bill_id
where r.status = 'posted' and r.has_gst;

-- HSN summary of outward supplies, by month.
create view public.v_hsn_summary with (security_invoker = true) as
select company_id,
       date_trunc('month', doc_date)::date as month,
       hsn_code,
       gst_rate,
       sum(qty)           as qty,
       sum(taxable_value) as taxable_value,
       sum(cgst_amount)   as cgst,
       sum(sgst_amount)   as sgst,
       sum(igst_amount)   as igst
from public.v_gst_sales_register
group by 1, 2, 3, 4;

-- Non-GST bills (bills of supply), and those that carry a taxable item.
create view public.v_non_gst_register with (security_invoker = true) as
select i.company_id,
       i.id as invoice_id,
       i.doc_no,
       i.doc_date,
       i.customer_id,
       i.bill_to_name as party_name,
       i.grand_total,
       i.non_gst_reason,
       exists (
         select 1
         from public.sales_invoice_lines l
         join public.items it on it.id = l.item_id
         where l.invoice_id = i.id and it.tax_category = 'taxable'
       ) as has_taxable_item
from public.sales_invoices i
where i.status = 'posted' and i.bill_type = 'non_gst' and not i.is_opening;

-- ---------------------------------------------------------------------------
-- Health check: every row returned is a cache that disagrees with its ledger.
-- An empty result means the books tally. Run nightly and after every test.
-- ---------------------------------------------------------------------------
create view public.v_health_check with (security_invoker = true) as
-- stock balance quantity and value against the stock ledger
select coalesce(b.company_id, g.company_id) as company_id,
       'stock_balance_vs_ledger'::text as check_name,
       coalesce(b.item_id, g.item_id)::text || ':' || coalesce(b.location_id, g.location_id)::text as ref,
       coalesce(b.qty_on_hand, 0)::numeric as cached,
       coalesce(g.qty, 0)::numeric         as from_ledger
from public.stock_balances b
full join (
  select company_id, item_id, location_id, sum(qty) as qty, sum(value) as value
  from public.stock_ledger group by 1, 2, 3
) g on g.company_id = b.company_id and g.item_id = b.item_id and g.location_id = b.location_id
where coalesce(b.qty_on_hand, 0) <> coalesce(g.qty, 0)
   or coalesce(b.value, 0) <> coalesce(g.value, 0)
union all
-- open layers against the stock balance
select coalesce(b.company_id, y.company_id),
       'stock_layers_vs_balance',
       coalesce(b.item_id, y.item_id)::text || ':' || coalesce(b.location_id, y.location_id)::text,
       coalesce(b.qty_on_hand, 0)::numeric,
       coalesce(y.qty, 0)::numeric
from public.stock_balances b
full join (
  select company_id, item_id, location_id, sum(qty_remaining) as qty, sum(value_remaining) as value
  from public.stock_layers group by 1, 2, 3
) y on y.company_id = b.company_id and y.item_id = b.item_id and y.location_id = b.location_id
where coalesce(b.qty_on_hand, 0) <> coalesce(y.qty, 0)
   or coalesce(b.value, 0) <> coalesce(y.value, 0)
union all
-- party ledger against open documents
select p.company_id,
       'party_ledger_vs_documents',
       p.id::text,
       coalesce(pl.balance, 0)::numeric,
       (coalesce(inv.outstanding, 0) - coalesce(rc.unallocated, 0)
        - coalesce(bill.outstanding, 0) + coalesce(pay.unallocated, 0))::numeric
from public.parties p
left join lateral (select sum(debit) - sum(credit) as balance
                   from public.party_ledger where party_id = p.id) pl on true
left join lateral (select sum(outstanding) as outstanding
                   from public.v_invoice_outstanding where customer_id = p.id) inv on true
left join lateral (select sum(unallocated) as unallocated
                   from public.v_receipt_unallocated where customer_id = p.id) rc on true
left join lateral (select sum(outstanding) as outstanding
                   from public.v_bill_outstanding where supplier_id = p.id) bill on true
left join lateral (select sum(unallocated) as unallocated
                   from public.v_payment_unallocated where supplier_id = p.id) pay on true
where coalesce(pl.balance, 0)
      <> coalesce(inv.outstanding, 0) - coalesce(rc.unallocated, 0)
         - coalesce(bill.outstanding, 0) + coalesce(pay.unallocated, 0);

-- Rights on the views, said in full for the same reason as in migration 0009:
-- a signed-in person may read them (the row rules of the tables beneath still
-- apply, because every view runs with the caller's rights); a visitor who is
-- not signed in gets nothing.
do $$
declare
  r record;
begin
  for r in
    select c.oid::regclass as v
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'v'
  loop
    execute format('revoke all on %s from anon, authenticated, service_role', r.v);
    execute format('grant select on %s to authenticated, service_role', r.v);
  end loop;
end $$;
