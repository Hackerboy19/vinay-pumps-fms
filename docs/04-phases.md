# Phases and tasks

Six phases. Work one phase at a time, top to bottom. A phase is done when its
exit test passes, and the next phase does not start before that.

The whole schema is applied in Setup. Later phases add functions, screens and
tests; they change the schema only through a new migration.

Since 30 December 2026 the system is built for many companies in one database
(`07-companies.md`). These six phases deliver the first company, Vinay Pumps.
Every function and test written in them works for any company and is tested
with two.

Estimated duration: about 15 weeks. The plan's earlier figure of 12 weeks was
set before first-in-first-out costing and GST were added.

| Phase | Estimate | Exit test |
| --- | --- | --- |
| 0. Setup | 1 week | CI is green on a fresh database; the Owner approves the mock-ups |
| 1. Money core | 4 weeks | Gate 1: every phase 1 test passes; outstanding and cash tally |
| 2. Stock and production | 4 weeks | Gate 2: every phase 2 test passes; stock tallies |
| 3. People and maintenance | 2 weeks | One month's payroll matches scenarios W1 to W6 |
| 4. Reports and hardening | 2 weeks | Gate 3: all 60 cases pass; a restore is rehearsed |
| 5. Go-live | 2 weeks | The Owner signs off opening balances and the first month-end |

## Phase 0: Setup

- [x] Create the repository with this pack's `supabase/` folder, `docs/` and
      `CLAUDE.md` (26 December 2026, branch `develop`).
- [x] Add the Next.js app (App Router, TypeScript). Next.js 16, every page
      under `/en` or `/hi` (26 December 2026).
- [x] Many-company foundation (30 December 2026): `companies`,
      `company_members`, `company_modules`, `platform_staff`; `company_id` on
      every table; links and uniqueness per company; row rules; self-check;
      `create_company`; tests with two companies (`07-companies.md`).
- [x] Vercel project `vinay-pumps-fms` for this repository; `main` is
      production (30 December 2026).
- [x] The database loads itself during a production build
      (`scripts/migrate.mjs`), `/api/health` reports on it, and every grant is
      written in the migrations. Tested on local PostgreSQL in both grant
      modes (30 December 2026).
- [ ] The owner creates the Amazon Aurora PostgreSQL database in Vercel and
      connects it to the project (`06-hosting.md`).
- [ ] The first production build after that loads the 66 tables on Aurora and
      `/api/health` says `ready`. Not yet run on Aurora.
- [ ] Create the first company, Vinay Pumps, and its Owner with
      `public.create_company`.
- [ ] Backups: retention set on purpose, a copy outside AWS, one restore tried.
- [ ] Generate TypeScript types from the database; commit them.
- [ ] Add pgTAP. Port `tests/local/smoke.sql` to pgTAP files under `supabase/tests/`.
- [ ] Add Playwright with one sign-in test.
- [x] CI on every push: fresh database, migrations, smoke test, separation
      tests and concurrency test (`.github/workflows/database-checks.yml`).
      First run green on 26 December 2026.
- [x] Lint, type check, unit tests and a production build in CI
      (`.github/workflows/web-checks.yml`).
- [ ] Add pgTAP and Playwright to CI.
- [ ] App shell: sign-in, role-aware left menu, top bar, English and Hindi, a
      single place that turns error codes into messages.
      Done: left menu of eleven entries, top bar, phone menu, English and
      Hindi, `src/lib/errors.ts`, `src/lib/format.ts`.
      Left, all needing the database: sign-in, hiding menu entries by role,
      and the search, financial-year chip, alerts bell and account menu in
      the top bar.
- [ ] Sign-in with password for all; one-time code as well for Owner and
      Accountant. Built in the app, since Aurora brings no sign-in
      (decision 15 in `05-decisions.md`).
      Drawn: `design/product/SignIn.dc.html` (31 December 2026).
- [ ] The database module in `src/lib/db/`: one transaction per request that
      becomes `authenticated` and sets the user and the company.
- [ ] After sign-in, choose the company (skipped when the person has one).
      Drawn: `design/product/ChooseCompany.dc.html`, and the company switcher
      at the top of the side menu.
- [ ] Setup screens: company profile, members and roles, settings, number series
      (with starting numbers), financial years, lock and unlock month.
      Drawn: `Company.dc.html`, `Team.dc.html` and `Settings.dc.html` in
      `design/product/`.
- [ ] Mock-ups for the Owner. Drawn, in `design/preview/`: Dashboard, Invoice
      form, Daily Expenses, Stock on hand, Production batch, Attendance, and the
      receipt form inside Cash and Bank. Payroll run drawn on 31 December 2026
      in `design/product/`, which is version 2 of every screen. Still to
      get: the Owner's sign-off.
- [ ] Collect from the factory: one real invoice, purchase bill, challan and
      salary sheet. Check every field on them has a home in the schema.

## Phase 1: Money core

Functions (rules in `01-posting-rules.md`, sections 4 to 6):

- [ ] `post_customer_receipt`, `cancel_customer_receipt`, `mark_cheque_cleared`, `bounce_customer_receipt`
- [ ] `allocate_receipt`, `unallocate_receipt`, `write_off_invoice`
- [ ] `post_purchase_bill`, `cancel_purchase_bill` (party ledger only; stock step comes in phase 2)
- [ ] `post_supplier_payment`, `cancel_supplier_payment`, `allocate_payment`, `unallocate_payment`, `write_off_bill`
- [ ] `post_expense`, `approve_expense`, `reject_expense`, `cancel_expense`, `close_cash_day`
- [ ] `post_account_transfer`, `cancel_account_transfer`, `post_other_cash_entry`, `cancel_other_cash_entry`
- [ ] `set_opening_cash`, `reconcile_cash_row`, `lock_month`, `unlock_month`
- [ ] `warnings_sales_invoice`, `warnings_customer_receipt`, `warnings_supplier_payment`, `warnings_expense`

Screens:

- [ ] Masters: parties, items, accounts, expense categories, payment modes
- [ ] Sales invoices: list with status tabs, form with bill type, post, cancel, print (Tax Invoice and Bill of Supply)
- [ ] Receipts: list, form with allocation grid, cheque actions, refund
- [ ] Customers: outstanding list, statement, ageing
- [ ] Purchase bills: list, form, post, cancel
- [ ] Supplier payments: due list, form with allocation grid
- [ ] Suppliers: outstanding list, statement, ageing, MSME days left
- [ ] Daily Expenses: the page in section 9 of the plan, with quick add, approval and close day
- [ ] Cash and Bank: balances, book per account, transfer, other entry
- [ ] Day book; audit log viewer
- [ ] Excel export on every list; attachments on documents

Tests: scenarios G1 to G4, R1, K1; cases 1 to 4, 6 to 15, 17 to 20, 24, 46 to 51,
53, 54, 56 to 58.

Gate 1: all of the above pass and `v_health_check` is empty after each.

## Phase 2: Stock and production

Functions (rules in section 7, and 4.5, 4.6, 5.3):

- [ ] `app.stock_in`, `app.stock_out`, `app.stock_reverse`
- [ ] Stock step added to `post_purchase_bill` and `cancel_purchase_bill`
- [ ] `post_stock_adjustment`, `cancel_stock_adjustment`
- [ ] `post_dispatch`, `cancel_dispatch`, `link_dispatch`
- [ ] `post_sales_return`, `cancel_sales_return`
- [ ] `post_purchase_return`, `cancel_purchase_return`
- [ ] `post_production_batch`, `cancel_production_batch`
- [ ] `warnings_dispatch`, `warnings_production_batch`, `warnings_purchase_bill`

Screens:

- [ ] Stock on hand; item ledger; stock count and adjustment
- [ ] Dispatch: pending per invoice, challan form, print, mark delivered
- [ ] Sales returns and purchase returns (credit and debit notes), with print
- [ ] Bills of materials
- [ ] Production: batch list, form with fill-from-BOM, batch sheet print
- [ ] Units and conversions; locations

Tests: scenarios G5, R2, F1 to F7, P1; cases 5, 16, 21 to 23, 25 to 36.

Gate 2: all of the above pass; a concurrency test with 20 simultaneous issues of
one item leaves the balance right and never below zero.

## Phase 3: People and maintenance

Functions (rules in section 8):

- [ ] `generate_payroll`, `set_payroll_adjustments`, `approve_payroll`
- [ ] `post_salary_payment`, `cancel_salary_payment`
- [ ] `post_employee_advance`, `cancel_employee_advance`
- [ ] `warnings_attendance`

Screens:

- [ ] Employees, pay rates, departments, shifts, holidays
- [ ] Attendance grid with shift change per person per day, in and out times
- [ ] Piece work entry
- [ ] Payroll run: generate, adjust, approve, pay, payslips, bank transfer sheet
- [ ] Advances
- [ ] Machines; maintenance board; job form with Pay; service schedule and calendar

Tests: scenarios W1 to W6; cases 37 to 45.

## Phase 4: Reports and hardening

- [ ] Dashboard cards, each opening its list
- [ ] Monthly P&L: sales before GST less returns, materials consumed, gross wages, expenses, maintenance
- [ ] GST registers, HSN summary and non-GST register, with Excel export
- [ ] Ageing, party statement PDF, stock valuation, production yield, attendance, expense analysis, maintenance cost and downtime
- [ ] Low-stock list; alerts for overdue bills, MSME days left, maintenance due, approvals waiting
- [ ] PDF templates: receipt, payment voucher, expense voucher, payslip, challan
- [ ] Drafts saved on the device and synced; posting needs a connection
- [ ] Nightly job: health check with alert, database dump and file copy to a second location
- [ ] Restore drill written down and rehearsed

Tests: cases 52, 55, 59, 60; then the full set of 60.

Gate 3: all 60 cases and all scenarios pass in CI; the restore drill succeeds.

## Phase 5: Go-live

- [ ] Excel import templates with a validation report: parties, items, bills of
      materials, employees and rates, machines
- [ ] Opening entries: stock (adjustment, reason opening), unpaid invoices and
      bills (opening documents), customer and supplier advances (opening
      receipts and payments), cash and bank (`set_opening_cash`), employee advances
- [ ] Opening totals match the old books to the rupee; the Owner signs off
- [ ] Number series set to continue the current invoice numbers
- [ ] Acceptance by role from a written script, in Hindi where needed
- [ ] Training session per role; one-page guide per screen
- [ ] Parallel run of 2 to 4 weeks with a weekly comparison of outstanding, stock and cash
- [ ] Lock the month before cut-over

## After go-live

One at a time, in the order of section 10 of the plan: bill of materials
costing reports, serial numbers and warranty, quotations and orders, purchase
orders, preventive maintenance reminders, bank statement import, reminders by
WhatsApp and email, daily owner summary, recurring expenses and budgets, price lists.
