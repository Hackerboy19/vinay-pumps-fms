-- 0004 Sales (8 tables): invoices, receipts, allocations, returns, dispatches.
--
-- Bill type is chosen on each invoice:
--   gst      tax invoice: CGST + SGST inside the state, IGST to another state
--   non_gst  bill of supply: no tax on any line
-- Freight, packing and other charges are invoice lines that use a 'charge'
-- item, so they are taxed like any other line. There is no header-level
-- freight or discount.

-- ---------------------------------------------------------------------------
-- 34. sales_invoices
-- ---------------------------------------------------------------------------
create table public.sales_invoices (
  id                 uuid primary key default gen_random_uuid(),
  bill_type          text not null check (bill_type in ('gst','non_gst')),
  customer_id        uuid not null references public.parties(id),
  due_date           date,
  is_opening         boolean not null default false,  -- unpaid invoice carried in at go-live
  opening_ref        text,                            -- its number in the old books
  -- frozen at posting, so later master changes cannot rewrite a printed bill
  bill_to_name       text,
  bill_to_address    text,
  bill_to_gstin      text,
  bill_to_state_code char(2) check (bill_to_state_code ~ '^[0-9]{2}$'),
  place_of_supply    char(2) check (place_of_supply ~ '^[0-9]{2}$'),
  is_interstate      boolean not null default false,
  non_gst_reason     text check (length(non_gst_reason) <= 500),
  taxable_total      app.amount not null default 0 check (taxable_total >= 0),
  discount_total     app.amount not null default 0 check (discount_total >= 0),
  cgst_total         app.amount not null default 0 check (cgst_total >= 0),
  sgst_total         app.amount not null default 0 check (sgst_total >= 0),
  igst_total         app.amount not null default 0 check (igst_total >= 0),
  round_off          app.amount not null default 0 check (round_off between -0.50 and 0.50),
  grand_total        app.amount not null default 0 check (grand_total >= 0),
  written_off        app.amount not null default 0 check (written_off >= 0),  -- set by write_off_invoice()
  remarks            text check (length(remarks) <= 500),
  check (written_off <= grand_total),
  check (bill_type = 'gst' or (cgst_total = 0 and sgst_total = 0 and igst_total = 0)),
  check (not is_interstate or (cgst_total = 0 and sgst_total = 0)),
  check (is_interstate or igst_total = 0),
  check (cgst_total = sgst_total),
  check (grand_total = taxable_total + cgst_total + sgst_total + igst_total + round_off)
);
select app.add_doc_columns('public.sales_invoices');
select app.add_stamps('public.sales_invoices');
select app.add_party_role_check('public.sales_invoices', 'customer_id', 'is_customer');
create index sales_invoices_customer_idx on public.sales_invoices (customer_id, doc_date);
alter table public.sales_invoices
  add check (due_date is null or due_date >= doc_date),
  add check (is_opening = (opening_ref is not null));

-- ---------------------------------------------------------------------------
-- 35. sales_invoice_lines
-- ---------------------------------------------------------------------------
create table public.sales_invoice_lines (
  id            uuid primary key default gen_random_uuid(),
  invoice_id    uuid not null references public.sales_invoices(id) on delete cascade,
  line_no       integer not null check (line_no > 0),
  item_id       uuid not null references public.items(id),
  description   text,                                   -- frozen item name at posting
  qty           app.qty not null check (qty > 0),
  unit_id       uuid not null references public.units(id),
  rate          app.rate not null check (rate >= 0),
  discount      app.amount not null default 0 check (discount >= 0),
  hsn_code      text,                                   -- frozen at posting
  gst_rate      app.pct not null default 0,             -- frozen at posting
  cgst_amount   app.amount not null default 0 check (cgst_amount >= 0),
  sgst_amount   app.amount not null default 0 check (sgst_amount >= 0),
  igst_amount   app.amount not null default 0 check (igst_amount >= 0),
  taxable_value app.amount generated always as
                  (round(qty * rate, 2) - discount) stored,
  line_total    app.amount generated always as
                  (round(qty * rate, 2) - discount + cgst_amount + sgst_amount + igst_amount) stored,
  unique (invoice_id, line_no),
  check (discount <= round(qty * rate, 2)),
  check (cgst_amount = sgst_amount),
  check (igst_amount = 0 or cgst_amount = 0)
);
create index sales_invoice_lines_item_idx on public.sales_invoice_lines (item_id);
select app.add_stamps('public.sales_invoice_lines');
select app.add_line_guard('public.sales_invoice_lines', 'sales_invoices', 'invoice_id');

-- ---------------------------------------------------------------------------
-- 36. customer_receipts  (money in from a customer, or a refund back to one)
-- ---------------------------------------------------------------------------
create table public.customer_receipts (
  id             uuid primary key default gen_random_uuid(),
  kind           text not null default 'receipt' check (kind in ('receipt','refund')),
  refund_of_id   uuid references public.customer_receipts(id),  -- the receipt whose unallocated money is refunded
  is_opening     boolean not null default false,                -- customer credit carried in at go-live: no cash entry
  customer_id    uuid not null references public.parties(id),
  account_id     uuid not null references public.accounts(id),
  mode_id        uuid not null references public.payment_modes(id),
  amount         app.amount not null check (amount > 0),
  reference_no   text check (length(reference_no) between 4 and 30),
  cheque_date    date,
  cheque_status  text check (cheque_status in ('pending','cleared','bounced')),
  bounced_on     date,
  remarks        text check (length(remarks) <= 500),
  check ((kind = 'refund') = (refund_of_id is not null)),
  check (not (is_opening and kind = 'refund')),
  check (coalesce(cheque_status = 'bounced', false) = (bounced_on is not null)),
  check (cheque_status is null or cheque_date is not null)
);
select app.add_doc_columns('public.customer_receipts');
select app.add_stamps('public.customer_receipts');
select app.add_party_role_check('public.customer_receipts', 'customer_id', 'is_customer');
create index customer_receipts_customer_idx on public.customer_receipts (customer_id, doc_date);
create index customer_receipts_ref_idx on public.customer_receipts (account_id, reference_no);

-- ---------------------------------------------------------------------------
-- 37. receipt_allocations  (which invoices a receipt pays; written by functions)
-- ---------------------------------------------------------------------------
create table public.receipt_allocations (
  id           uuid primary key default gen_random_uuid(),
  receipt_id   uuid not null references public.customer_receipts(id),
  invoice_id   uuid not null references public.sales_invoices(id),
  amount       app.amount not null check (amount > 0),
  allocated_at timestamptz not null default now(),
  allocated_by uuid default app.uid() references public.users(id),
  unique (receipt_id, invoice_id)
);
create index receipt_allocations_invoice_idx on public.receipt_allocations (invoice_id);

-- ---------------------------------------------------------------------------
-- 38. sales_returns, 39. sales_return_lines  (credit notes)
-- ---------------------------------------------------------------------------
create table public.sales_returns (
  id            uuid primary key default gen_random_uuid(),
  bill_type     text not null check (bill_type in ('gst','non_gst')),  -- follows the invoice
  customer_id   uuid not null references public.parties(id),
  invoice_id    uuid references public.sales_invoices(id),
  reason        text not null check (btrim(reason) <> '' and length(reason) <= 500),
  is_interstate boolean not null default false,
  taxable_total app.amount not null default 0 check (taxable_total >= 0),
  cgst_total    app.amount not null default 0 check (cgst_total >= 0),
  sgst_total    app.amount not null default 0 check (sgst_total >= 0),
  igst_total    app.amount not null default 0 check (igst_total >= 0),
  round_off     app.amount not null default 0 check (round_off between -0.50 and 0.50),
  grand_total   app.amount not null default 0 check (grand_total >= 0),
  check (bill_type = 'gst' or (cgst_total = 0 and sgst_total = 0 and igst_total = 0)),
  check (cgst_total = sgst_total),
  check (grand_total = taxable_total + cgst_total + sgst_total + igst_total + round_off)
);
select app.add_doc_columns('public.sales_returns');
select app.add_stamps('public.sales_returns');
select app.add_party_role_check('public.sales_returns', 'customer_id', 'is_customer');
create index sales_returns_invoice_idx on public.sales_returns (invoice_id);

create table public.sales_return_lines (
  id              uuid primary key default gen_random_uuid(),
  return_id       uuid not null references public.sales_returns(id) on delete cascade,
  line_no         integer not null check (line_no > 0),
  invoice_line_id uuid references public.sales_invoice_lines(id),
  item_id         uuid not null references public.items(id),
  location_id     uuid references public.locations(id),  -- where the goods go back; null = not restocked
  condition       text not null default 'good' check (condition in ('good','damaged')),
  qty             app.qty not null check (qty > 0),
  rate            app.rate not null check (rate >= 0),    -- net price credited per unit
  gst_rate        app.pct not null default 0,             -- from the invoice line
  cgst_amount     app.amount not null default 0 check (cgst_amount >= 0),
  sgst_amount     app.amount not null default 0 check (sgst_amount >= 0),
  igst_amount     app.amount not null default 0 check (igst_amount >= 0),
  taxable_value   app.amount generated always as (round(qty * rate, 2)) stored,
  line_total      app.amount generated always as
                    (round(qty * rate, 2) + cgst_amount + sgst_amount + igst_amount) stored,
  unique (return_id, line_no),
  check (cgst_amount = sgst_amount),
  check (igst_amount = 0 or cgst_amount = 0)
);
select app.add_stamps('public.sales_return_lines');
select app.add_line_guard('public.sales_return_lines', 'sales_returns', 'return_id');

-- ---------------------------------------------------------------------------
-- 40. dispatches, 41. dispatch_lines  (challans; stock leaves here)
-- ---------------------------------------------------------------------------
create table public.dispatches (
  id               uuid primary key default gen_random_uuid(),
  customer_id      uuid not null references public.parties(id),
  invoice_id       uuid references public.sales_invoices(id),  -- null = to be billed
  transporter_id   uuid references public.parties(id),
  transporter_name text,
  vehicle_no       text check (vehicle_no ~ '^([A-Z]{2}[0-9]{1,2}[A-Z]{0,3}[0-9]{4}|[0-9]{2}BH[0-9]{4}[A-Z]{1,2})$'),
  lr_no            text,
  lr_date          date,
  eway_bill_no     text check (eway_bill_no ~ '^[0-9]{12}$'),
  driver_name      text,
  driver_phone     text check (driver_phone ~ '^\+91[6-9][0-9]{9}$'),
  freight          app.amount check (freight >= 0),
  freight_paid_by  text check (freight_paid_by in ('company','customer')),
  delivered_on     date,
  remarks          text check (length(remarks) <= 500)
);
select app.add_doc_columns('public.dispatches');
select app.add_stamps('public.dispatches');
select app.add_party_role_check('public.dispatches', 'customer_id', 'is_customer');
select app.add_party_role_check('public.dispatches', 'transporter_id', 'is_transporter');
create index dispatches_invoice_idx on public.dispatches (invoice_id);
alter table public.dispatches
  add check (delivered_on is null or delivered_on >= doc_date);

create table public.dispatch_lines (
  id              uuid primary key default gen_random_uuid(),
  dispatch_id     uuid not null references public.dispatches(id) on delete cascade,
  line_no         integer not null check (line_no > 0),
  invoice_line_id uuid references public.sales_invoice_lines(id),
  item_id         uuid not null references public.items(id),
  location_id     uuid not null references public.locations(id),
  qty             app.qty not null check (qty > 0),
  unique (dispatch_id, line_no)
);
create index dispatch_lines_invoice_line_idx on public.dispatch_lines (invoice_line_id);
select app.add_stamps('public.dispatch_lines');
select app.add_line_guard('public.dispatch_lines', 'dispatches', 'dispatch_id');
