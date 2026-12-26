# Decisions

What is settled, what is still open, and where this pack changed the plan.

## Settled by the owner (26 December 2026)

| Decision | Answer | Where it lives |
| --- | --- | --- |
| GST | The company is GST-registered; each bill is generated as GST or non-GST | `sales_invoices.bill_type`; `02-gst-rules.md` |
| Stock valuation | First-in-first-out | `stock_layers`, `stock_layer_issues`; posting rules section 7 |
| Monthly staff and absences | Pay is cut for unpaid absent days | Posting rules section 8.1 |
| Shifts | Set as needed for each employee and each day | `shifts`, `employees.default_shift_id`, `attendance.shift_id`, `production_batches.shift_id` |
| Hosting | A Hostinger VPS (KVM 2, Mumbai, Ubuntu 24.04 with Docker) runs everything: self-hosted Supabase (PostgreSQL, sign-in, API) and the web app. Hostinger's Business web hosting offers only MySQL, so it is not used for the database | Phase 0; `06-hosting.md` |
| Backups | Ours to run, since self-hosted Supabase has no managed backups: Hostinger weekly VPS backup plus a nightly database dump kept off the server, and a restore rehearsed before go-live | Phase 0 and Phase 4 |
| Language | English and Hindi, switchable per user | Web app, from the first screen |
| Phones | Attendance and Daily Expenses must work well on a phone; the rest must be usable on one | Web app layout |
| Bills | A bill prints and saves as PDF and can be shared on WhatsApp | Phase 1 |
| Exports | Registers and reports download as Excel files for the accountant | Phase 1 onwards |
| Code | GitHub repository `Hackerboy19/vinay-pumps-fms`; work goes to `develop`, releases to `main`; every push runs the database checks | `.github/workflows/database-checks.yml` |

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
| 11 | State of registration | Rajasthan (08) | `company.state_code` |
| 12 | Is the company a registered micro or small enterprise | Not printed on bills | `company.udyam_no` |
| 13 | Internet reliability at the factory | Drafts offline, posting online | Phase 4 |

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
