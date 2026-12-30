# Acceptance tests

Sixty edge cases and twenty-four worked scenarios, with the expected result of each.
A phase is finished only when every test marked for it passes.

Every expected figure below was computed by script, not by hand. Figures marked
**(run)** are also asserted against the real database by `tests/local/smoke.sql`
or `tests/local/concurrency.sh`.

## How to write them

- Database tests are SQL scripts under `tests/local/`, run by `run.sh` on plain
  PostgreSQL. They run twice in CI: on a server that grants nothing by default
  (Amazon Aurora) and on one that grants everything (classic Supabase).
- Each test runs in a transaction that is rolled back.
- Tests use fixed dates in December 2026. Freeze the clock by replacing
  `app.today()` inside the test transaction, for example to return `2026-12-31`.
- Run as the Owner unless the test names another role. Switch user with
  `set_config('request.jwt.claim.sub', '<user id>', true)` and `set local role authenticated`.
- A request also names its company. Set it with
  `set_config('request.headers', '{"x-company-id":"<company id>"}', true)`.
  Without it every read returns no rows.
- Every test file uses two companies and ends by showing that the second sees
  and changes nothing of what the test did in the first.
- After every test, `select count(*) from v_health_check` must be 0.
- Screen tests (marked UI) use Playwright against the test database.

## Fixtures

Company A in Rajasthan (state 08), GST-registered, runs every scenario.
Company B in Gujarat (state 24), GST-registered, holds the same codes and is
there to prove separation. Both are made with `public.create_company`, first
financial year 2026-27, settings as created. December 2026 has 31 days.

| Code | What | Details |
| --- | --- | --- |
| C1 | Customer, Jaipur Dealer | State 08, registered, 30 credit days, credit limit ₹1,00,000 |
| C2 | Customer, Gujarat Dealer | State 24, registered, 0 credit days |
| S1 | Supplier, Local Supplier | State 08, unregistered |
| S2 | Supplier, Casting Works | State 08, registered, MSME small, 60 credit days |
| PUMP | Finished good | Nos, HSN 8413, 18% |
| HANDPUMP | Finished good | Nos, HSN 8413, 5% |
| CASTING | Raw material | Kg, 18% |
| MOTOR | Raw material | Nos, 18% |
| FREIGHT | Charge item, not stocked | 18% |
| CASH, BANK | Accounts | One cash, one bank |
| E1 | Employee, monthly | ₹26,000 a month |
| E2 | Employee, daily | ₹650 a day |
| E3 | Employee, monthly | ₹24,000 to 15 Dec, ₹27,000 from 16 Dec |
| E4 | Employee, monthly | Joined 11 Dec, ₹31,000 |

## Worked scenarios

### Sales and GST

**G1 (run). GST bill in the same state.** C1, 10 Dec: 2 PUMP at 12,450.50 with
discount 500; 1 FREIGHT at 850.

| Figure | Expected |
| --- | --- |
| Number | INV/26-27/0001 |
| Taxable total | 25,251.00 |
| CGST, SGST | 2,272.59 each |
| IGST | 0.00 |
| Round-off | −0.18 |
| Grand total | 29,796.00 |
| Due date | 2027-01-09 |
| C1 balance | 29,796.00 |

**G2 (run). GST bill to another state.** C2, 11 Dec: 3 PUMP at 9,999.99.
Taxable 29,999.97. IGST 5,399.99. CGST and SGST 0. Round-off +0.04. Grand total
35,400.00. Place of supply 24.

**G3 (run). Non-GST bill.** C1, 12 Dec: 1 PUMP at 11,000, `bill_type` non_gst.
Without a reason: `NON_GST_REASON_REQUIRED`. With a reason: number
BOS/26-27/0001, all tax 0, grand total 11,000.00, listed in `v_non_gst_register`
with `has_taxable_item` true, absent from `v_gst_sales_register`.

**G4. Lower rate.** C1: 4 HANDPUMP at 2,350. Taxable 9,400.00. CGST 235.00,
SGST 235.00. Grand total 9,870.00.

**G5. Credit note.** One of the two pumps of G1 comes back. Net unit price
12,200.50. CGST 1,098.05, SGST 1,098.05. Sum 14,396.60. Round-off +0.40. Credit
note total 14,397.00.

### Receipts

**R1. One receipt, two invoices.** Open: A = G1 (29,796, due 9 Jan) and
B = G3 (11,000, due 11 Jan). Receipt of 35,000 with automatic allocation.

| After | A outstanding | B outstanding | Receipt unallocated | C1 balance |
| --- | --- | --- | --- | --- |
| Receipt 1: 35,000 | 0 | 5,796 | 0 | 5,796 |
| Receipt 2: 10,000 | 0 | 0 | 4,204 | −4,204 |

Allocations: receipt 1 → A 29,796 and B 5,204. Receipt 2 → B 5,796.

**R2. Credit note on a paid invoice.** After R1, post G5 against A. A now shows
returned 14,397 and received 15,399. Receipt 1 shows unallocated 14,397. C1
balance −18,601. A refund of 14,397 against receipt 1 brings receipt 1's
unallocated to 0 and C1's balance to −4,204.

### Stock: first-in-first-out

**F1. Two layers.** CASTING: receive 10 Kg at 100 on 1 Dec, 10 Kg at 120 on 5 Dec.

| Step | Value out | Layers left |
| --- | --- | --- |
| Issue 15 Kg on 8 Dec | 1,600.00 (10 at 100, 5 at 120) | 5 Kg, 600.00 |
| Issue 5 Kg on 9 Dec | 600.00 | none |

**F2. Rounding.** Receive 3 Kg for a total of 100.00. Three issues of 1 Kg cost
33.33, then 33.34, then 33.33. Total 100.00. Layer value ends at exactly 0.

**F3. Landed cost.** Bill with other charges 300: line 1, 100 Kg at 50; line 2,
200 Kg at 25. Each line takes 150 of the charges. Layer 1: 5,150.00, rate
51.5000. Layer 2: 5,150.00, rate 25.7500.

**F3b. Uneven shares.** Other charges 250: line 1, 37.5 Kg at 412.40 (15,465.00);
line 2, 12 Nos at 95 (1,140.00). Shares 232.84 and 17.16. Layer 1: 15,697.84,
rate 418.6091. Layer 2: 1,157.16, rate 96.4300.

**F3c. No input credit.** A line of 10 at 500 with 18% GST and `itc_eligible`
false: layer value 5,900.00, rate 590.0000.

**F4. Reversal.** After the first issue of F1, cancel the issuing document. The
layers return to 10 Kg, 1,000.00 and 10 Kg, 1,200.00. The ledger holds the issue
and its reversal.

**F5. Back-dated receipt.** After the first issue of F1, post a receipt of
10 Kg at 90 dated 3 Dec. The issue of 8 Dec keeps its cost of 1,600.00. An issue
of 8 Kg on 10 Dec costs 720.00, drawn from the 3 Dec layer. Left: 2 Kg, 180.00
(3 Dec) and 5 Kg, 600.00 (5 Dec). Stock value 780.00.

**F6. Back-dated issue refused.** Receive 10 Kg on 1 Dec, issue 10 Kg on 8 Dec,
receive 10 Kg on 9 Dec. An issue of 2 Kg dated 5 Dec fails with
`INSUFFICIENT_STOCK_ON_DATE`.

**F7. Unit conversion.** Bill: 2 MT of CASTING at 62,000 per MT, conversion
factor 1000. Stock rises by 2,000.000 Kg, value 1,24,000.00, rate 62.0000.

### Production

**P1. Batch cost.** CASTING layers: 30 Kg at 80 and 40 Kg at 90. MOTOR layer:
25 Nos at 1,500. Batch: consume 50 Kg CASTING and 10 MOTOR; produced 10 PUMP,
rejected 2.

| Figure | Expected |
| --- | --- |
| CASTING cost | 4,200.00 (30 at 80, 20 at 90) |
| MOTOR cost | 15,000.00 |
| Material cost | 19,200.00 |
| Good output | 8 PUMP, layer value 19,200.00 |
| Unit cost | 2,400.0000 |
| Rejected | 2 PUMP in Rejected, value 0.00 |
| CASTING left | 20 Kg, 1,800.00 |
| MOTOR left | 15 Nos, 22,500.00 |

With a bill of materials of 4.8 Kg CASTING per pump, expected use is 48 Kg and
the variance is 4.17%: below the 5% setting, so no flag. At 51 Kg used the
variance is 6.25% and `BOM_VARIANCE` is raised.

### Payroll (December 2026)

**W1. Monthly with absences and overtime.** E1: 2 absent days, 1 half day,
10 overtime hours, open advance 5,000.

| Figure | Expected |
| --- | --- |
| Payable days | 28.5 |
| Basic pay | 23,903.23 |
| Overtime rate | 209.68 (2 × 26,000 ÷ 31 ÷ 8) |
| Overtime pay | 2,096.80 |
| Gross pay | 26,000.03 |
| Advance recovered | 5,000.00 |
| Net pay | 21,000.03 |

**W2. Daily.** E2: 22 present, 2 half days, 12 overtime hours. Basic 14,950.00.
Overtime rate 162.50. Overtime pay 1,950.00. Gross 16,900.00.

**W3. Rate change in the month.** E3, no absences: basic 25,548.39
(15 days at 24,000 ÷ 31 plus 16 days at 27,000 ÷ 31, rounded once).

**W4. Joined mid-month.** E4: payable days 21. Basic 21,000.00.

**W5. Advance above pay.** Gross 8,000, open advance 12,000. Recovered 8,000.
Net 0.00. Open advance carried forward 4,000.

**W6. Short month.** Monthly 28,000 in February 2027 with 3 unpaid days:
basic 25,000.00.

### Cash

**K1. A day at the cash box.** Opening cash 20,000.

| Step | Cash balance |
| --- | --- |
| Expense 1,200, cash | 18,800 |
| Expense 6,500, cash, above the 5,000 threshold, by a non-approver | 18,800 (pending, no number) |
| Transfer 10,000 from CASH to BANK | 8,800 |
| Close day, counted 8,800 | difference 0 |
| Owner approves the 6,500 voucher | 2,300 |

## The sixty edge cases

Phase: 1 money core, 2 stock, 3 people, 4 reports and hardening.

### Documents and money

| No. | Phase | When | Then |
| --- | --- | --- | --- |
| 1 | 1 | The same draft insert, with the same id, is sent twice; then the invoice is posted twice | The second insert fails on the primary key and one row exists. The second post fails with `NOT_DRAFT` (run) and the ledger has one row |
| 2 | 1 | Twenty invoices are posted at the same moment | Twenty different, consecutive numbers; no gap (run) |
| 3 | 1 | A posted invoice is updated, then cancelled with a reason, then another is posted | Update fails with `DOC_LOCKED`. Cancel leaves the number, adds a reversing row, balance returns to its earlier value. The next bill takes the next number (run) |
| 4 | 1 | November is locked; a bill dated 28 Nov is posted. A Sales user posts a bill dated more than 7 days back | `PERIOD_LOCKED` (run). `BACKDATE_LIMIT` (run); the Owner can post it |
| 5 | 2 | Scenario F5 | Posted costs unchanged; the back-dated layer is drawn first from now on |
| 6 | 1 | With today frozen at 2 Apr 2027: one bill dated 31 Mar 2027, one dated 1 Apr 2027 | The first takes the next 26-27 number. The second is INV/27-28/0001 |
| 7 | 1 | A party with a posted bill is deleted; then made inactive and used on a new bill | Delete fails on the foreign key (run). Posting fails with `PARTY_INACTIVE` |
| 8 | 1 | C1 is renamed after G1 is posted | G1 still shows `bill_to_name` Jaipur Dealer |
| 9 | 1 | A party is added with the same name in different case and spacing; another with an existing GSTIN | Both fail on their unique index (name: run) |
| 10 | 1 | The same supplier bill number is entered twice for one supplier in a year | The second fails on `purchase_bills_supplier_bill_uq` (run) |
| 11 | 1 | C1 pays 10,000 before any bill; G1 is then posted and the 10,000 allocated | Balance −10,000, then 19,796; G1 outstanding 19,796 |
| 12 | 1 | Scenario R1 | As tabled |
| 13 | 1 | A cheque dated after today is posted. A cheque of 29,796 is posted against G1 on 12 Dec and bounces on 16 Dec | `POST_DATED`. After posting, G1 outstanding 0. After the bounce, G1 outstanding 29,796, no allocation, party and cash rows dated 16 Dec, receipt not counted as credit |
| 14 | 1 | G1 is paid 29,790; an Accountant writes off 6; then tries to write off 25 on another bill | G1 is paid, C1 balance 0. The second fails with `NOT_ALLOWED`; the Owner can do it |
| 15 | 1 | A line has discount above its amount, zero quantity or a negative rate | Each fails a check (first two: run) |
| 16 | 2 | Scenario R2 | As described |
| 17 | 1 | After G1, PUMP's GST rate is changed to 12 and its sale rate changed | G1's line still holds 18 and its totals. Credit note G5 still uses 18 |
| 18 | 1 | C1 has balance 80,000 and limit 1,00,000; a bill of 29,796 is posted, first with blocking off, then on | Warning `CREDIT_LIMIT`, bill posts. With blocking on, a Sales user gets `CREDIT_LIMIT`; the Owner can post |
| 19 | 1 | Scenario G3 | As described (run) |
| 20 | 1 | One party is both customer and supplier: a bill to it of 50,000 and a bill from it of 30,000 | One balance of 20,000 receivable; the statement lists both |

### Stock and production

| No. | Phase | When | Then |
| --- | --- | --- | --- |
| 21 | 2 | 5 PUMP in stock; a dispatch of 6 is posted | `INSUFFICIENT_STOCK`, available 5; nothing is written |
| 22 | 2 | 10 PUMP in stock; two dispatches of 6 are posted at the same moment | One posts; the other fails with available 4. Balance 4 |
| 23 | 2 | Scenario F7 | As described |
| 24 | 1 | A line of 0.5 PUMP is posted | `QTY_DECIMALS` (run) |
| 25 | 2 | CASTING shows 100 Kg; a count finds 97. A Store user posts the count | Store user: `NOT_ALLOWED`. Approved by the Owner: stock out of 3 Kg at first-in-first-out cost, reason on the document |
| 26 | 2 | An invoice line of 10 PUMP is dispatched as 6, then 5, then 4 | 6 posts, pending 4. 5 fails with `OVER_DISPATCH`. 4 posts, pending 0 |
| 27 | 2 | A challan is posted with no invoice, then linked with `link_dispatch` | Stock leaves at posting. It lists as to be billed, then as linked; no stock movement on linking |
| 28 | 2 | G1 has a posted dispatch and is cancelled | `HAS_DISPATCH` |
| 29 | 2 | 100 Kg CASTING bought at 50 with 18% GST; 10 Kg returned | Stock −10 Kg, −500.00. Layer left 90 Kg, 4,500.00. Supplier debited 590.00 |
| 30 | 2 | Scenario P1 at 50 Kg and at 51 Kg | No flag at 50 Kg. `BOM_VARIANCE` at 51 Kg; the batch still posts |
| 31 | 2 | A batch needs 50 Kg CASTING and 10 MOTOR; only 40 Kg CASTING is in stock | `INSUFFICIENT_STOCK` naming CASTING; no MOTOR is issued either |
| 32 | 2 | Scenario P1; then 1 rejected PUMP is moved to Finished by a rework adjustment | 8 good at 2,400.0000; 2 rejected at 0. After rework: Rejected 1, Finished 9 with a new layer of value 0 |
| 33 | 2 | The P1 batch is cancelled; in a second run 1 PUMP is dispatched first | CASTING and MOTOR layers return to their starting values and the output is removed. In the second run: `STOCK_USED` |
| 34 | 2 | Scrap is added by adjustment and 120 Kg sold on a GST bill at 32 | Taxable 3,840.00, tax 691.20, grand total 4,531.00. Dispatch reduces scrap stock |
| 35 | 2 | Opening adjustment: 200 Kg CASTING at 78.50 | One layer of 15,700.00, ledger type `opening` |
| 36 | 2 | A receipt is posted at rate 0 | Warning `ZERO_RATE_RECEIPT`; on confirm it posts with value 0 |

### People and payroll

| No. | Phase | When | Then |
| --- | --- | --- | --- |
| 37 | 3 | Attendance for one employee and day is entered twice | The second fails on the unique rule (run) |
| 38 | 3 | A night shift runs from 20:00 on 10 Dec to 08:00 on 11 Dec | One row with `att_date` 10 Dec |
| 39 | 3 | Scenario W4 | Payable days 21; basic 21,000.00 |
| 40 | 3 | Scenario W3 | Basic 25,548.39 |
| 41 | 3 | Scenario W5 | Recovered 8,000; net 0; 4,000 carried forward |
| 42 | 3 | An employee leaves on 20 Dec with an advance of 3,000 open | Payable days run to 20 Dec; the line and the dashboard flag the open advance |
| 43 | 3 | December payroll is approved; attendance for 1 Dec is changed | `PAYROLL_LOCKED` (run) |
| 44 | 3 | W1's net pay is paid as 10,000 cash and 11,000.03 bank; then 1 more is paid | Run becomes paid after the second payment. The third fails with `OVERPAID` |
| 45 | 3 | An employee works six days of 11 worked hours in one week, 3 overtime hours each | Warning `WEEKLY_HOURS` (66 against 48). Overtime 18 hours. `QUARTERLY_OT` when the quarter passes 144 |

### Cash and bank

| No. | Phase | When | Then |
| --- | --- | --- | --- |
| 46 | 1 | 10,000 is transferred from CASH to BANK | Two cash ledger rows of type `transfer`; CASH −10,000, BANK +10,000; nothing in the P&L |
| 47 | 1 | Cash in hand is 8,800 and a cash expense of 9,000 is posted, with blocking off and then on | Warning `CASH_SHORT` and it posts. With blocking on it fails with `CASH_SHORT` |
| 48 | 1 | A bank row is reconciled; then its amount is updated directly | `reconciled_on` is set. The update fails with `APPEND_ONLY` |
| 49 | 1 | Two receipts into BANK carry the same reference number | Warning `DUPLICATE_REFERENCE` on the second |
| 50 | 1 | C1 pays 1,50,000 then 60,000 in cash on one day. One payee is paid 6,000 then 5,000 in cash on one day | `CASH_RECEIPT_LIMIT` on the second receipt. `CASH_EXPENSE_LIMIT` on the second voucher |
| 51 | 1 | The Owner takes 25,000 from CASH as drawings | Other cash entry, money out 25,000; the P&L is unchanged |

### System and data

| No. | Phase | When | Then |
| --- | --- | --- | --- |
| 52 | 4, UI | A draft is created with the network off, then the network returns. Post is pressed while offline | The draft syncs once, with one row. Post is refused offline with a clear message |
| 53 | 1 | A user's `is_active` is set to false, or their membership of the company is | Every read returns no rows and every function fails with `NO_ACTIVE_COMPANY` (run) |
| 54 | 1 | A ledger row or an audit row is updated or deleted | `APPEND_ONLY` (run). Every post and cancel has an audit row (run) |
| 55 | 4 | Last night's backup is restored into the test database | Row counts match and `v_health_check` is empty |
| 56 | 1 | Two users save the same draft from version N | The first changes one row and the version becomes N + 1. The second changes none (run) |
| 57 | 1 | The server clock reads 19:30 UTC on 31 Dec | `app.today()` is 1 Jan 2027 (run) |
| 58 | 1 | A Sales user reads payroll, inserts a ledger row, enters a purchase bill, cancels a bill | No rows; permission denied; row-level security error; `NOT_ALLOWED` (run) |
| 59 | 4 | A cache row is deliberately altered in a test | `v_health_check` returns that row; it is empty before (run) |
| 60 | 4 | A full dump is restored to plain PostgreSQL with the auth stub | `tests/local/run.sh` passes on it |

## Company separation

Nine cases beside the sixty. All are asserted against the real database by
`tests/local/separation.sql` **(run)**. Company B's Owner is the one trying.

| No. | When | Then |
| --- | --- | --- |
| S1 | Company A has rows in at least twenty tables | So there is something to hide |
| S2 | B's Owner reads every table and every view | Not one row of A. B's own rows are there |
| S3 | B's Owner inserts a row marked as A's; makes a bill of B for a customer of A; adds a line with an item of A; updates and deletes A's rows; posts and cancels A's bills; changes B's own status | Row-level security error; `WRONG_PARTY_ROLE`; foreign key error; no row changed; `NOT_FOUND`; permission denied |
| S4 | A request names a company the user is not a member of, no company, or a value that is not an id. A platform admin uses the client app | No rows anywhere; functions fail with `NO_ACTIVE_COMPANY` |
| S5 | The same cross-company rows are written by a superuser, who passes every row rule | The links refuse them; the ledger guard refuses a row for another company |
| S6 | B is set view-only, then closed | View-only: reads work, writes fail, posting fails with `COMPANY_READ_ONLY`. Closed: nothing can be read |
| S7 | The sales module is switched off for B | B reads no bills and posting fails with `MODULE_OFF`. A is unaffected |
| S8 | A member of A is switched off. A's Owner is made a Viewer in B | The first reads nothing. The second is an Owner in A and a Viewer in B, each in its own request |
| S9 | A has locked November and approved December's payroll. B posts a bill dated in November and marks attendance in December. B changes a setting | Both succeed; B's bill takes B's next number; A's setting is unchanged |

`tests/local/concurrency.sh` posts twenty bills in each company at the same
moment: each company's numbers run without a gap or a duplicate **(run)**.
