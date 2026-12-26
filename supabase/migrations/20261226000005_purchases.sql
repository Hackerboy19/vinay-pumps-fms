-- 0005 Purchases (6 tables): bills, payments, allocations, returns.
--
-- A purchase bill is entered as the supplier billed it: with GST (has_gst) or
-- without. doc_date is the supplier's bill date. doc_no is our own entry number.

-- ---------------------------------------------------------------------------
-- 42. purchase_bills
-- ---------------------------------------------------------------------------
create table public.purchase_bills (
  id               uuid primary key default gen_random_uuid(),
  supplier_id      uuid not null references public.parties(id),
  supplier_bill_no text not null check (btrim(supplier_bill_no) <> ''),
  bill_no_key      text generated always as (app.name_key(supplier_bill_no)) stored,
  received_on      date,
  due_date         date,
  is_opening       boolean not null default false,   -- unpaid bill carried in at go-live
  has_gst          boolean not null default true,
  is_interstate    boolean not null default false,
  supplier_gstin   text,                              -- frozen at posting
  taxable_total    app.amount not null default 0 check (taxable_total >= 0),
  other_charges    app.amount not null default 0 check (other_charges >= 0),  -- untaxed additions
  cgst_total       app.amount not null default 0 check (cgst_total >= 0),
  sgst_total       app.amount not null default 0 check (sgst_total >= 0),
  igst_total       app.amount not null default 0 check (igst_total >= 0),
  round_off        app.amount not null default 0 check (round_off between -0.99 and 0.99),
  grand_total      app.amount not null default 0 check (grand_total >= 0),
  written_off      app.amount not null default 0 check (written_off >= 0),  -- set by write_off_bill()
  remarks          text check (length(remarks) <= 500),
  check (written_off <= grand_total),
  check (has_gst or (cgst_total = 0 and sgst_total = 0 and igst_total = 0)),
  check (not is_interstate or (cgst_total = 0 and sgst_total = 0)),
  check (is_interstate or igst_total = 0),
  check (cgst_total = sgst_total),
  check (grand_total = taxable_total + other_charges + cgst_total + sgst_total + igst_total + round_off)
);
select app.add_doc_columns('public.purchase_bills');
select app.add_stamps('public.purchase_bills');
select app.add_party_role_check('public.purchase_bills', 'supplier_id', 'is_supplier');
-- The same supplier bill cannot be entered twice in a year (cancelled entries excepted).
create unique index purchase_bills_supplier_bill_uq
  on public.purchase_bills (supplier_id, fy_id, bill_no_key) where status <> 'cancelled';
create index purchase_bills_supplier_idx on public.purchase_bills (supplier_id, doc_date);
alter table public.purchase_bills
  add check (due_date is null or due_date >= doc_date);

-- ---------------------------------------------------------------------------
-- 43. purchase_bill_lines
-- ---------------------------------------------------------------------------
create table public.purchase_bill_lines (
  id            uuid primary key default gen_random_uuid(),
  bill_id       uuid not null references public.purchase_bills(id) on delete cascade,
  line_no       integer not null check (line_no > 0),
  item_id       uuid not null references public.items(id),
  location_id   uuid references public.locations(id),      -- where stocked items are received
  qty           app.qty not null check (qty > 0),          -- in the unit on the bill
  unit_id       uuid not null references public.units(id), -- unit on the bill
  conv_factor   numeric(18,6) not null default 1 check (conv_factor > 0), -- bill unit to stock unit
  rate          app.rate not null check (rate >= 0),       -- per bill unit, before GST
  hsn_code      text,
  gst_rate      app.pct not null default 0,
  cgst_amount   app.amount not null default 0 check (cgst_amount >= 0),
  sgst_amount   app.amount not null default 0 check (sgst_amount >= 0),
  igst_amount   app.amount not null default 0 check (igst_amount >= 0),
  itc_eligible  boolean not null default true,             -- false: tax is added to stock cost
  taxable_value app.amount generated always as (round(qty * rate, 2)) stored,
  line_total    app.amount generated always as
                  (round(qty * rate, 2) + cgst_amount + sgst_amount + igst_amount) stored,
  unique (bill_id, line_no),
  check (cgst_amount = sgst_amount),
  check (igst_amount = 0 or cgst_amount = 0)
);
create index purchase_bill_lines_item_idx on public.purchase_bill_lines (item_id);
select app.add_stamps('public.purchase_bill_lines');
select app.add_line_guard('public.purchase_bill_lines', 'purchase_bills', 'bill_id');

-- ---------------------------------------------------------------------------
-- 44. supplier_payments  (money out to a supplier, or a refund from one)
-- ---------------------------------------------------------------------------
create table public.supplier_payments (
  id           uuid primary key default gen_random_uuid(),
  kind         text not null default 'payment' check (kind in ('payment','refund')),
  refund_of_id uuid references public.supplier_payments(id),  -- the payment whose unallocated money came back
  is_opening   boolean not null default false,                -- advance to a supplier carried in at go-live: no cash entry
  supplier_id  uuid not null references public.parties(id),
  account_id   uuid not null references public.accounts(id),
  mode_id      uuid not null references public.payment_modes(id),
  amount       app.amount not null check (amount > 0),
  reference_no text check (length(reference_no) between 4 and 30),
  cheque_date  date,
  remarks      text check (length(remarks) <= 500),
  check ((kind = 'refund') = (refund_of_id is not null)),
  check (not (is_opening and kind = 'refund'))
);
select app.add_doc_columns('public.supplier_payments');
select app.add_stamps('public.supplier_payments');
select app.add_party_role_check('public.supplier_payments', 'supplier_id', 'is_supplier');
create index supplier_payments_supplier_idx on public.supplier_payments (supplier_id, doc_date);
create index supplier_payments_ref_idx on public.supplier_payments (account_id, reference_no);

-- ---------------------------------------------------------------------------
-- 45. payment_allocations  (which bills a payment settles; written by functions)
-- ---------------------------------------------------------------------------
create table public.payment_allocations (
  id           uuid primary key default gen_random_uuid(),
  payment_id   uuid not null references public.supplier_payments(id),
  bill_id      uuid not null references public.purchase_bills(id),
  amount       app.amount not null check (amount > 0),
  allocated_at timestamptz not null default now(),
  allocated_by uuid default app.uid() references public.users(id),
  unique (payment_id, bill_id)
);
create index payment_allocations_bill_idx on public.payment_allocations (bill_id);

-- ---------------------------------------------------------------------------
-- 46. purchase_returns, 47. purchase_return_lines  (debit notes)
-- ---------------------------------------------------------------------------
create table public.purchase_returns (
  id            uuid primary key default gen_random_uuid(),
  supplier_id   uuid not null references public.parties(id),
  bill_id       uuid references public.purchase_bills(id),
  has_gst       boolean not null default true,       -- follows the bill
  is_interstate boolean not null default false,
  reason        text not null check (btrim(reason) <> '' and length(reason) <= 500),
  taxable_total app.amount not null default 0 check (taxable_total >= 0),
  cgst_total    app.amount not null default 0 check (cgst_total >= 0),
  sgst_total    app.amount not null default 0 check (sgst_total >= 0),
  igst_total    app.amount not null default 0 check (igst_total >= 0),
  round_off     app.amount not null default 0 check (round_off between -0.99 and 0.99),
  grand_total   app.amount not null default 0 check (grand_total >= 0),
  check (has_gst or (cgst_total = 0 and sgst_total = 0 and igst_total = 0)),
  check (cgst_total = sgst_total),
  check (grand_total = taxable_total + cgst_total + sgst_total + igst_total + round_off)
);
select app.add_doc_columns('public.purchase_returns');
select app.add_stamps('public.purchase_returns');
select app.add_party_role_check('public.purchase_returns', 'supplier_id', 'is_supplier');
create index purchase_returns_bill_idx on public.purchase_returns (bill_id);

create table public.purchase_return_lines (
  id            uuid primary key default gen_random_uuid(),
  return_id     uuid not null references public.purchase_returns(id) on delete cascade,
  line_no       integer not null check (line_no > 0),
  bill_line_id  uuid references public.purchase_bill_lines(id),
  item_id       uuid not null references public.items(id),
  location_id   uuid references public.locations(id),      -- where the goods leave from
  qty           app.qty not null check (qty > 0),          -- in stock unit
  rate          app.rate not null check (rate >= 0),       -- price debited per stock unit
  gst_rate      app.pct not null default 0,
  cgst_amount   app.amount not null default 0 check (cgst_amount >= 0),
  sgst_amount   app.amount not null default 0 check (sgst_amount >= 0),
  igst_amount   app.amount not null default 0 check (igst_amount >= 0),
  taxable_value app.amount generated always as (round(qty * rate, 2)) stored,
  line_total    app.amount generated always as
                  (round(qty * rate, 2) + cgst_amount + sgst_amount + igst_amount) stored,
  unique (return_id, line_no),
  check (cgst_amount = sgst_amount),
  check (igst_amount = 0 or cgst_amount = 0)
);
select app.add_stamps('public.purchase_return_lines');
select app.add_line_guard('public.purchase_return_lines', 'purchase_returns', 'return_id');
