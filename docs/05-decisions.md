# Decisions

What is settled, what is still open, and where this pack changed the plan.

## Settled by the owner (26 December 2026)

| Decision | Answer | Where it lives |
| --- | --- | --- |
| GST | The company is GST-registered; each bill is generated as GST or non-GST | `sales_invoices.bill_type`; `02-gst-rules.md` |
| Stock valuation | First-in-first-out | `stock_layers`, `stock_layer_issues`; posting rules section 7 |
| Monthly staff and absences | Pay is cut for unpaid absent days | Posting rules section 8.1 |
| Shifts | Set as needed for each employee and each day | `shifts`, `employees.default_shift_id`, `attendance.shift_id`, `production_batches.shift_id` |
| Hosting | Replaced on 30 December 2026, see below. It was a Hostinger VPS running self-hosted Supabase; the server was never bought | `06-hosting.md` |
| Backups | A copy outside the database provider and a restore rehearsed before go-live. The details wait for the database | Phase 0 and Phase 4 |
| Language | English and Hindi, switchable per user | Web app, from the first screen |
| Phones | Attendance and Daily Expenses must work well on a phone; the rest must be usable on one | Web app layout |
| Bills | A bill prints and saves as PDF and can be shared on WhatsApp | Phase 1 |
| Exports | Registers and reports download as Excel files for the accountant | Phase 1 onwards |
| Code | GitHub repository `Hackerboy19/vinay-pumps-fms`; work goes to `develop`, releases to `main`; every push runs the database checks | `.github/workflows/database-checks.yml` |

## Settled on 30 December 2026: one system for many companies

| Decision | Answer | Where it lives |
| --- | --- | --- |
| Who the system is for | Vinay Pumps first, then other factories. The developer states that he owns the code and may sell it to others | `07-companies.md` |
| How companies share it | One database. Every business row carries `company_id`; nothing is shared between companies | Migrations `…000001` and `…000009` |
| How a request names its company | The `x-company-id` request header, accepted only when the signed-in user is an active member of that company | `app.current_company_id()` |
| Roles, permissions, settings, number series, financial years | Each company has its own | `app.seed_company` |
| A person in several companies | Allowed, with a role in each | `company_members` |
| A company that stops paying | Becomes view-only, then closed. Its data is never deleted for non-payment | `companies.status` |
| Starter data | Written when a company is created; `seed.sql` is empty | `public.create_company` |

## Settled on 30 December 2026: where it runs

| Decision | Answer | Where it lives |
| --- | --- | --- |
| Web app | Vercel, project `vinay-pumps-fms`, production from `main` | `06-hosting.md` |
| Database | Amazon Aurora PostgreSQL, created through Vercel. The owner chose AWS after Vercel refused a third free Supabase database | `06-hosting.md` |
| Sign-in and API | Supabase's are not used. The app talks to the database from the server and has its own sign-in, still to be built | `06-hosting.md`, "What choosing AWS changes" |
| Loading the database | A production build on Vercel does it; nobody does it by hand | `scripts/migrate.mjs` |
| Rights on tables | Every grant is written in the migrations; nothing depends on what a server grants by default | Migration `…000009`, section 3 |
| Another app's database | Never shared. The deploy script refuses a database that holds tables it did not create | `scripts/migrate.mjs` |

## Open, with the default the build follows

Each default is a setting or a seed value, so changing it later needs no code change.

| No. | Decision | Default in force | Where to change it |
| --- | --- | --- | --- |
| 1 | Books of account, or beside the accountant's software | Beside; registers exported monthly | Process only |
| 2 | Payroll: divisor for monthly staff, weekly off, paid leave, PF and ESI | Calendar days; weekly offs, holidays and paid leave are paid for monthly staff; no PF or ESI | `settings.monthly_pay_divisor`; posting rules 8.1 |
| 3 | Serial numbers, warranty, ISI mark | Not in the core build | `items.is_serialized`, `items.warranty_months` exist for later |
| 4 | Number of products and materials; written bills of materials | Start with the main products | Data |
| 5 | Sales flow: quotations and orders | Invoice first | Later feature |
| 6 | Purchase flow: goods and bill together, purchase orders | Together | Later feature |
| 7 | Users and devices (language and phones are settled above) | Seven roles | `roles`, `role_permissions` |
| 8 | Expense approval threshold and who closes the day | Above ₹5,000 needs approval; the cashier closes | `settings.expense_approval_threshold` |
| 9 | Go-live date and source of opening balances | 1 April 2027 | Phase 5 |
| 10 | Hosting | Settled above: Hostinger VPS | Phase 0 |
| 11 | State of registration | Rajasthan (08) | `companies.state_code` |
| 12 | Is the company a registered micro or small enterprise | Not printed on bills | `companies.udyam_no` |
| 13 | Internet reliability at the factory | Drafts offline, posting online | Phase 4 |
| 14 | Where the database runs | Settled above: Amazon Aurora PostgreSQL through Vercel | `06-hosting.md` |
| 15 | How sign-in is built without Supabase: the library, and how one-time codes are sent | Not chosen | Before the sign-in screen |
| 16 | A paid Vercel plan. The Hobby plan is for personal, non-commercial use | Hobby, while nothing is sold | Before a paying client uses it |

For the accountant to confirm before go-live: the GST rate and HSN code of each
item; which sales, if any, may go on a non-GST bill; how non-GST bills already
issued are treated; whether this system will be the company's books of account.

## Where this pack changes the plan

Writing the schema and rules out in full exposed gaps. Each change below is now
the rule. The SQL and these documents win over the plan document where they differ.

| No. | Change | Reason |
| --- | --- | --- |
| 1 | 63 tables, not 62: `cash_day_closes` added | The Daily Expenses page's Close day needs a place to keep the count |
| 2 | Freight, packing and other charges are invoice lines using a `charge` item. No header freight or discount | A header charge would escape GST; a line is taxed correctly |
| 3 | A cheque counts as received when posted. A bounce reverses it and reopens the invoices. A cheque dated after today stays a draft | Simpler than a two-stage receipt, and the ledger is right on every date |
| 4 | Back-dated stock entries do not re-cost entries already posted | Ledger rows are never rewritten. Rules in posting rules 7.4 |
| 5 | Stock can never go below zero. There is no override | First-in-first-out has no cost for stock that has no layer |
| 6 | Layers track remaining value as well as quantity; the last unit of a layer takes the value left | Removes rounding drift between layers and ledger |
| 7 | A credit note on a paid invoice releases receipt allocations, newest first | Keeps invoice outstanding at zero or above and the released money visible as credit |
| 8 | Refunds, write-offs and opening documents are modelled: `kind`, `refund_of_id`, `written_off`, `is_opening` | Without them the document balances cannot tally with the party ledger |
| 9 | Every document uses `doc_no` and `doc_date` | One naming rule for lists, search and numbering |
| 10 | Parties with posted entries cannot be merged in this version. Duplicates are prevented by name, GSTIN and a phone warning | Ledger rows are append-only, so their party cannot be changed |
| 11 | Expense category Maintenance added to the workbook's nine | Paying for a maintenance job creates an expense voucher |
| 12 | Cancel is allowed only while the document's month is open; the reversal carries the document's date | Month totals stay stable once a month is locked |
| 13 | Estimate revised from 12 to about 15 weeks | First-in-first-out and GST were added after the first estimate |
| 14 | 66 tables, not 63: the single-row `company` became `companies`, and `company_members`, `company_modules` and `platform_staff` were added. Every other table gained `company_id` | The system is sold to many companies |
| 15 | A person's role and employee record moved from `users` to `company_members` | A person can belong to several companies, with a role in each |
| 16 | Three new error codes: `NO_ACTIVE_COMPANY`, `COMPANY_READ_ONLY`, `MODULE_OFF`. A user who is switched off now gets `NO_ACTIVE_COMPANY` from a function, not `NOT_ALLOWED` | The person is told the real reason |
| 17 | The twelve migration files were edited in place on 30 December 2026 | No database had been built from them yet. From the first real database on, a migration is never edited |
