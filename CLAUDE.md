# Vinay Pumps Factory Management System

A web system that replaces an 18-sheet Excel workbook for a pump factory in
India: sales, purchases, stock, production, attendance and payroll, daily
expenses, maintenance, cash and bank. Users are the owner, an accountant and
shop-floor staff, on desktop and phone, in English and Hindi.

It is built to be sold to many factories. Every client is a company, all
companies share one database, and no company may ever see another's data.
Vinay Pumps is the first company. Read `docs/07-companies.md` before touching
the database.

Read this file first in every session. Then read the document for the task in hand.

## Where things are

| Path | What it is |
| --- | --- |
| `docs/01-posting-rules.md` | How every document posts to the ledgers. The contract for all functions |
| `docs/02-gst-rules.md` | GST and non-GST bills, tax arithmetic, registers |
| `docs/03-acceptance-tests.md` | 60 edge cases and 24 worked scenarios with expected figures |
| `docs/04-phases.md` | The task list, phase by phase. Work top to bottom |
| `docs/05-decisions.md` | Settled and open decisions; where the pack overrides the plan |
| `docs/06-hosting.md` | Where it runs: one Hostinger VPS with self-hosted Supabase; backups |
| `docs/07-companies.md` | Many companies in one database: how they are kept apart, and the rules for new tables, functions and views |
| `docs/schema-reference.md` | Every table and column, generated from the database |
| `design/preview/` | The eleven screens of the clickable preview shown to the owner, as reference for layout, colours and wording |
| `supabase/migrations/` | The schema. The source of truth |
| `supabase/seed.sql` | Empty. A company's starter data is written by `public.create_company` (migration `…000012`) |
| `tests/local/` | Runs the migrations on plain PostgreSQL with two companies: smoke test, separation tests, concurrency test, fault test |

When a document and the SQL disagree, the SQL is right and the document needs fixing.

## Stack

- PostgreSQL on Supabase: database, auth, storage, row-level security.
  Production is self-hosted Supabase on a Hostinger VPS (`docs/06-hosting.md`),
  not Supabase's cloud. Use nothing that only the cloud platform offers.
- Business logic in PostgreSQL functions. The web app never computes a figure
  that is stored.
- Next.js with the App Router and TypeScript.
- pgTAP for database tests (`supabase test db`), Playwright for screens.

Supabase and Next.js change often. Check their current documentation before
using an API from memory, and prefer the versions the project already pins.
This is Next.js 16 with Cache Components on: `proxy.ts` replaces
`middleware.ts`, `params` and `cookies()` are promises, and several route
segment options are gone. Its own guides ship in `node_modules/next/dist/docs/`;
read the relevant one first.

## Commands

```bash
supabase start                 # local stack
supabase db reset              # rebuild the local database from migrations and seed
supabase test db               # pgTAP tests in supabase/tests
supabase gen types typescript --local > src/lib/database.types.ts
supabase migration new <name>  # a new migration file

npm run dev                    # the web app on http://localhost:3000
npm run lint                   # ESLint
npm run typecheck              # route types, then tsc
npm test                       # unit tests (Vitest), files named *.test.ts
npm run build                  # production build

./tests/local/run.sh           # same schema on plain PostgreSQL, two companies, smoke and separation tests
./tests/local/concurrency.sh   # twenty postings at once in each company
./tests/local/faults.sh        # breaks the separation on purpose; the tests must fail each time
psql -X -q -At -d vp_test -f tools/schema_reference.sql > docs/schema-reference.md
```

## Rules that are never broken

1. **Only posting functions write to a ledger.** `stock_ledger`, `party_ledger`,
   `cash_ledger`, `stock_layers`, `stock_layer_issues`, `stock_balances`,
   `receipt_allocations`, `payment_allocations`, `payroll_lines` and
   `cash_day_closes` are never written from the web app or from a migration's data fix.
2. **Ledger rows are never updated or deleted.** A correction is a reversing row.
3. **A posted document is never edited.** It is cancelled by its function, with
   a reason, and a new one is made.
4. **Every figure is recomputed in the database at posting.** Totals from the
   client are display only.
5. **Every posting function follows the nine steps** in posting rules section 1,
   and is copied from `post_sales_invoice`.
6. **No floating point for money or quantity.** Use the `app.amount`, `app.qty`
   and `app.rate` types in SQL and decimal strings in TypeScript.
7. **No limit or switch in code.** It goes in `settings`.
8. **No hard delete of a master.** Set `is_active = false`.
9. **Every new table** gets `app.add_stamps`, the audit trigger and row-level
   security written the way the map in migration `…000009` writes it. The
   self-check, `select app.self_check();`, must pass.
10. **Never edit an applied migration.** Add a new one.
11. **Never expose a function that runs arbitrary SQL**, and never use the
    service role key in the browser.
12. **Business dates are plain dates in Indian time.** Use `app.today()`, never
    `current_date` or the browser's clock, for a date that is stored.

Rules that keep companies apart (`docs/07-companies.md`):

13. **Every table belongs to a company.** `app.add_stamps` adds `company_id`.
    Only `users`, `companies` and `platform_staff` are shared.
14. **Every link between two company tables carries the company:**
    `foreign key (company_id, x_id) references x (company_id, id)`.
15. **Every uniqueness rule starts with `company_id`.**
16. **Every row rule tests `company_id = (select app.current_company_id())`**
    before it looks at the role.
17. **A posting function tests the company itself.** It passes every row rule,
    so it reads its header with `app.in_company(company_id)`, then passes the
    document's `company_id` to every helper and writes it on every ledger row.
18. **Every view carries `company_id`** and is `security_invoker`.
19. **The company comes from `app.current_company_id()` only.** Never take a
    company id from a parameter or a row sent by the client to decide whose
    data to act on. Never expose the `app` schema through the API.
20. **Every migration that adds a table ends with `select app.self_check();`**
    It raises if rules 13 to 16 are broken.

## How to do a task

1. Take the next unchecked task in `docs/04-phases.md`. Do not skip ahead.
2. Read its rules in `docs/01-posting-rules.md` or `docs/02-gst-rules.md`.
3. Write the pgTAP tests first, from `docs/03-acceptance-tests.md`, using its
   exact figures.
4. Write the function in a new migration. Run `supabase db reset` and
   `supabase test db`.
5. Build the screen against the function.
6. Regenerate types and `docs/schema-reference.md` if the schema changed.
7. Tick the task. Commit with the task's name.

Done means: its tests pass, `select count(*) from v_health_check` is 0 after
each test, the smoke and concurrency scripts still pass, and types and lint are clean.

Every database test uses two companies, and proves that the second can neither
see nor change what the test did in the first (`tests/local/separation.sql`
shows the pattern).

If a rule is unclear or a test figure looks wrong, stop and ask. Do not guess
and do not change an expected figure to make a test pass.

## Conventions

**Database**

- Tables are plural snake_case. Every document has `doc_no`, `doc_date`,
  `fy_id`, `status`, `version`.
- Functions callable from the app live in `public`: `post_x`, `cancel_x`,
  `warnings_x`. Helpers live in `app`.
- Functions are `security definer set search_path = public, app`, start with
  `app.require(module, action)`, and are granted to `authenticated` only.
  Revoke from `public` and `anon` by name: a new function is open to everyone
  until told otherwise.
- Errors: `raise exception 'CODE: detail'`. Codes are capitals with
  underscores and never change once used.
- Lists of allowed values are `check` constraints on `text`, not enum types.

**Web app**

- Server components and server actions by default. Call posting functions
  through `supabase.rpc`.
- Every request to the database carries the header `x-company-id`: the company
  the person chose. One place creates the Supabase client and sets it. No
  header means no rows, by design.
- The client creates the row id (UUID) before the first save, so a retry cannot
  make a second row.
- Updates to a draft filter on `id` and `version`. Zero rows changed means
  someone else saved first: show the conflict.
- One module maps error codes to messages in English and Hindi:
  `src/lib/errors.ts`. Never show a raw database error. A new code in a
  migration needs its words there, or `npm test` fails.
- Money prints in Indian grouping (₹12,34,567.00). Dates print as DD-MM-YYYY.
  Use `formatMoney`, `formatQty`, `formatRate` and `formatDate` from
  `src/lib/format.ts`. They take decimal strings and never round.
- Every page lives under its language, `/en/...` or `/hi/...`
  (`src/app/[lang]/`). All wording goes in `src/lib/i18n/en.ts` and `hi.ts`,
  never in a component. A key missing from `hi.ts` is a type error.
- Before Post or Cancel, show what it will do, then confirm.
- Every list has search, filters, a totals row and Excel export. Escape cells
  that start with `=`, `+`, `-` or `@` on export.

**Screens** follow section 9 of the plan and the preview designs in
`design/preview/`: a left menu of eleven entries with a top bar; list,
document form and report page types; Attendance and Daily Expenses must work
well on a phone; status colours grey Draft, blue Posted,
amber Part paid or Pending, green Paid or Approved, red Overdue or Cancelled.

## What not to do

- Do not add a table, column or feature that is not in the plan or the task list.
  Propose it instead.
- Do not weaken a check, a trigger or a policy to get past an error.
- Do not put tax advice in the product. Rates and HSN codes are data the
  accountant confirms.
