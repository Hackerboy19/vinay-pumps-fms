-- 0003 Stock (6 tables): ledger, first-in-first-out layers, balances, adjustments.
-- Valuation is first-in-first-out. Stock can never go below zero, because an
-- issue has no cost unless a layer exists to draw it from.
-- The exact layer rules are in docs/01-posting-rules.md, section "Stock".

-- ---------------------------------------------------------------------------
-- 28. stock_ledger  (insert-only; written only by posting functions)
-- ---------------------------------------------------------------------------
create table public.stock_ledger (
  id             uuid primary key default gen_random_uuid(),
  seq            bigint generated always as identity unique,   -- strict insert order
  posting_date   date not null,
  item_id        uuid not null references public.items(id),
  location_id    uuid not null references public.locations(id),
  qty            app.qty not null check (qty <> 0),            -- + in, - out, in stock unit
  rate           app.rate not null check (rate >= 0),          -- cost per stock unit
  value          app.amount not null,                          -- signed cost of the movement
  txn_type       text not null check (txn_type in (
                   'opening','purchase','purchase_return',
                   'production_issue','production_output','rejection',
                   'dispatch','sales_return','adjustment','transfer')),
  source_table   text not null,
  source_id      uuid not null,
  source_line_id uuid,
  is_reversal    boolean not null default false,
  reverses_id    uuid references public.stock_ledger(id),
  created_at     timestamptz not null default now(),
  created_by     uuid default app.uid() references public.users(id),
  check (is_reversal = (reverses_id is not null)),
  check (value = 0 or sign(value) = sign(qty))
);
create unique index stock_ledger_reversed_once_uq
  on public.stock_ledger (reverses_id) where reverses_id is not null;
create index stock_ledger_item_idx
  on public.stock_ledger (item_id, location_id, posting_date, seq);
create index stock_ledger_source_idx
  on public.stock_ledger (source_table, source_id);

-- ---------------------------------------------------------------------------
-- 29. stock_layers  (one first-in-first-out cost layer per receipt)
-- ---------------------------------------------------------------------------
create table public.stock_layers (
  id            uuid primary key default gen_random_uuid(),
  item_id       uuid not null references public.items(id),
  location_id   uuid not null references public.locations(id),
  ledger_id     uuid not null unique references public.stock_ledger(id),
  received_on   date not null,
  seq           bigint not null,                    -- copy of the ledger seq: tie-break within a day
  rate            app.rate not null check (rate >= 0),   -- value_received / qty_received, for display
  qty_received    app.qty not null check (qty_received > 0),
  qty_remaining   app.qty not null,
  value_received  app.amount not null check (value_received >= 0),
  value_remaining app.amount not null,
  check (qty_remaining >= 0 and qty_remaining <= qty_received),
  check (value_remaining >= 0 and value_remaining <= value_received),
  check (qty_remaining > 0 or value_remaining = 0)       -- an empty layer holds no value
);
-- The first-in-first-out order: oldest date first, then insert order.
create index stock_layers_fifo_idx
  on public.stock_layers (item_id, location_id, received_on, seq) where qty_remaining > 0;

-- ---------------------------------------------------------------------------
-- 30. stock_layer_issues  (which layers each issue drew from)
-- ---------------------------------------------------------------------------
create table public.stock_layer_issues (
  id              uuid primary key default gen_random_uuid(),
  issue_ledger_id uuid not null references public.stock_ledger(id),
  layer_id        uuid not null references public.stock_layers(id),
  qty             app.qty not null check (qty > 0),
  value           app.amount not null check (value >= 0),   -- cost taken from the layer
  unique (issue_ledger_id, layer_id)
);
create index stock_layer_issues_layer_idx on public.stock_layer_issues (layer_id);

-- ---------------------------------------------------------------------------
-- 31. stock_balances  (cache of the ledger; rebuilt by the health check)
-- ---------------------------------------------------------------------------
create table public.stock_balances (
  item_id     uuid not null references public.items(id),
  location_id uuid not null references public.locations(id),
  qty_on_hand app.qty not null default 0 check (qty_on_hand >= 0),
  value       app.amount not null default 0 check (value >= 0),
  updated_at  timestamptz not null default now(),
  primary key (item_id, location_id)
);

-- ---------------------------------------------------------------------------
-- 32. stock_adjustments, 33. stock_adjustment_lines
-- ---------------------------------------------------------------------------
create table public.stock_adjustments (
  id          uuid primary key default gen_random_uuid(),
  reason      text not null check (reason in (
                'opening','physical_count','damage','shortage','found','rework','correction')),
  notes       text check (length(notes) <= 500),
  approved_by uuid references public.users(id),
  approved_at timestamptz,
  check ((approved_by is null) = (approved_at is null))
);
select app.add_doc_columns('public.stock_adjustments');
select app.add_stamps('public.stock_adjustments');

create table public.stock_adjustment_lines (
  id             uuid primary key default gen_random_uuid(),
  adjustment_id  uuid not null references public.stock_adjustments(id) on delete cascade,
  line_no        integer not null check (line_no > 0),
  item_id        uuid not null references public.items(id),
  location_id    uuid not null references public.locations(id),
  to_location_id uuid references public.locations(id),   -- rework: move to another location
  system_qty     app.qty,                                -- balance shown when counting
  counted_qty    app.qty check (counted_qty >= 0),
  diff_qty       app.qty not null check (diff_qty <> 0), -- + adds stock, - removes stock
  rate           app.rate check (rate >= 0),             -- cost of added stock
  unique (adjustment_id, line_no),
  check (diff_qty < 0 or rate is not null),              -- added stock must carry a cost
  check (to_location_id is null or to_location_id <> location_id),
  check (to_location_id is null or diff_qty < 0)         -- a move leaves the source location
);
select app.add_stamps('public.stock_adjustment_lines');
select app.add_line_guard('public.stock_adjustment_lines', 'stock_adjustments', 'adjustment_id');
