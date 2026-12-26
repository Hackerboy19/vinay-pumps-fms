-- 0006 Production (2 tables): batches and the raw material each batch used.

-- ---------------------------------------------------------------------------
-- 48. production_batches
-- ---------------------------------------------------------------------------
create table public.production_batches (
  id                   uuid primary key default gen_random_uuid(),
  product_id           uuid not null references public.items(id),
  bom_id               uuid references public.bom(id),
  shift_id             uuid not null references public.shifts(id),
  supervisor_id        uuid references public.employees(id),
  machine_id           uuid references public.machines(id),
  output_location_id   uuid not null references public.locations(id),  -- good output
  rejected_location_id uuid references public.locations(id),           -- rejected output
  planned_qty          app.qty check (planned_qty > 0),
  produced_qty         app.qty not null check (produced_qty > 0),
  rejected_qty         app.qty not null default 0 check (rejected_qty >= 0),
  good_qty             app.qty generated always as (produced_qty - rejected_qty) stored,
  rejection_reason_id  uuid references public.rejection_reasons(id),
  material_cost        app.amount check (material_cost >= 0),  -- filled at posting
  unit_cost            app.rate check (unit_cost >= 0),        -- filled at posting
  remarks              text check (length(remarks) <= 500),
  check (rejected_qty <= produced_qty),
  check (rejected_qty = 0 or rejected_location_id is not null),
  check (rejected_qty = 0 or rejection_reason_id is not null)
);
select app.add_doc_columns('public.production_batches');
select app.add_stamps('public.production_batches');
create index production_batches_product_idx on public.production_batches (product_id, doc_date);

-- ---------------------------------------------------------------------------
-- 49. production_consumption
-- ---------------------------------------------------------------------------
create table public.production_consumption (
  id          uuid primary key default gen_random_uuid(),
  batch_id    uuid not null references public.production_batches(id) on delete cascade,
  line_no     integer not null check (line_no > 0),
  item_id     uuid not null references public.items(id),
  location_id uuid not null references public.locations(id),
  qty         app.qty not null check (qty > 0),             -- in stock unit
  unit_id     uuid not null references public.units(id),
  rate        app.rate check (rate >= 0),                   -- filled at posting: amount / qty
  amount      app.amount check (amount >= 0),               -- filled at posting: first-in-first-out cost
  unique (batch_id, line_no)
);
create index production_consumption_item_idx on public.production_consumption (item_id);
select app.add_stamps('public.production_consumption');
select app.add_line_guard('public.production_consumption', 'production_batches', 'batch_id');
