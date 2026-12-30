# Posting rules

How every document reaches the ledgers. These rules are the contract: build each
function to match them exactly, and prove it with the tests in
`03-acceptance-tests.md`.

Two functions are already built and tested as the pattern to copy:
`post_sales_invoice` and `cancel_sales_invoice`, in migration `…000011`.

## 1. The pattern

Every posting or cancelling function follows these nine steps, in this order,
inside one transaction.

1. `perform app.require(module, action)` to check the permission. It also
   checks that the user is a member of the request's company, that the company
   is not view-only, and that the module is switched on.
2. `perform set_config('app.posting', 'on', true)` to raise the posting flag.
3. `select … where id = p_id and app.in_company(company_id) for update` on the
   header row. A document of another company is `NOT_FOUND`.
4. Check status, date, period and masters.
5. Recompute every figure from the lines. Totals sent by the client are never trusted.
6. `app.next_doc_no(doc_type, doc_date, company_id)` to take the number.
7. Insert the ledger rows, each with the document's `company_id`.
8. Stamp the header: `doc_no`, `status`, `posted_at`, `posted_by`, frozen values.
9. `app.log_action(table, id, action, reason, details, company_id)`.

From step 3 on, the company is the document's own `company_id`, passed to every
helper by name. A posting function runs with the owner's rights and passes
every row rule, so this is what keeps it inside one company
(`07-companies.md`, section 5).

Fixed rules:

- Functions live in schema `public`, are `security definer` with
  `set search_path = public, app`, and are granted to `authenticated` only.
- Error messages start with a stable code in capitals, then a colon, for example
  `NOT_DRAFT: …`. The UI maps codes to English and Hindi text.
- A document's ledger rows carry the document's own `doc_date`.
- **Cancel** is allowed only while the document's month is open. It writes
  reversing rows with the original date, so that month nets to zero. After the
  month is locked, correct with a credit note, debit note or a new entry.
- A cancelled document keeps its number. Numbers are never reused.
- Dates: every posting function calls `app.assert_doc_date(doc_date, company_id)`. The date
  may not be after `app.today()`, may not be more than `backdate_days_limit`
  days before today unless the user has `admin / approve`, and must fall in an
  open period.
- When a function touches several stock rows or several invoices, lock them in
  ascending id order to avoid deadlocks.
- Saving is idempotent: the client creates the row id. A repeated insert fails
  on the primary key and the client treats that as success. A repeated post
  fails with `NOT_DRAFT`.

## 2. Function list

Names, arguments and permissions are fixed. Each returns the document number
unless noted.

### Phase 1: money core

| Function | Arguments | Permission |
| --- | --- | --- |
| `post_sales_invoice` (built) | id | sales / create |
| `cancel_sales_invoice` (built) | id, reason | sales / cancel |
| `post_customer_receipt` | id, allocations jsonb default null | receipts_payments / create |
| `cancel_customer_receipt` | id, reason | receipts_payments / cancel |
| `mark_cheque_cleared` | receipt_id, cleared_on | receipts_payments / create |
| `bounce_customer_receipt` | receipt_id, bounced_on, reason | receipts_payments / create |
| `allocate_receipt` | receipt_id, allocations jsonb | receipts_payments / create |
| `unallocate_receipt` | receipt_id, invoice_id | receipts_payments / create |
| `write_off_invoice` | invoice_id, amount, reason | receipts_payments / create, or admin / approve above the limit |
| `post_purchase_bill` | id | purchases / create |
| `cancel_purchase_bill` | id, reason | purchases / cancel |
| `post_supplier_payment` | id, allocations jsonb default null | receipts_payments / create |
| `cancel_supplier_payment` | id, reason | receipts_payments / cancel |
| `allocate_payment` | payment_id, allocations jsonb | receipts_payments / create |
| `unallocate_payment` | payment_id, bill_id | receipts_payments / create |
| `write_off_bill` | bill_id, amount, reason | as for invoices |
| `post_expense` | id | expenses / create (returns null when approval is pending) |
| `approve_expense` | id | expenses / approve |
| `reject_expense` | id, reason | expenses / approve |
| `cancel_expense` | id, reason | expenses / cancel |
| `close_cash_day` | account_id, close_date, counted_balance, reason | expenses / create |
| `post_account_transfer` | id | cash_bank / create |
| `cancel_account_transfer` | id, reason | cash_bank / cancel |
| `post_other_cash_entry` | id | cash_bank / create |
| `cancel_other_cash_entry` | id, reason | cash_bank / cancel |
| `set_opening_cash` | account_id, as_of, amount | admin / create |
| `reconcile_cash_row` | ledger_id, reconciled_on, statement_ref | cash_bank / create |
| `lock_month` | month | admin / approve |
| `unlock_month` | month, reason | admin / approve |

`allocations` is a JSON array of `{"invoice_id": "…", "amount": 1234.00}` (or
`bill_id`). `null` means allocate automatically, oldest due date first. `[]`
means allocate nothing.

### Phase 2: stock

| Function | Arguments | Permission |
| --- | --- | --- |
| `app.stock_in` (internal) | item, location, date, qty, value, txn_type, source_table, source_id, source_line_id | none: called by posting functions |
| `app.stock_out` (internal) | item, location, date, qty, txn_type, source_table, source_id, source_line_id; returns value | none |
| `app.stock_reverse` (internal) | ledger_id | none |
| `post_stock_adjustment` | id | stock / approve |
| `cancel_stock_adjustment` | id, reason | stock / cancel |
| `post_dispatch` | id | dispatch / create |
| `cancel_dispatch` | id, reason | dispatch / cancel |
| `link_dispatch` | dispatch_id, invoice_id | dispatch / create |
| `post_sales_return` | id | sales / create |
| `cancel_sales_return` | id, reason | sales / cancel |
| `post_purchase_return` | id | purchases / create |
| `cancel_purchase_return` | id, reason | purchases / cancel |
| `post_production_batch` | id | production / create |
| `cancel_production_batch` | id, reason | production / cancel |

`post_purchase_bill` and `cancel_purchase_bill` gain their stock step in this phase.

### Phase 3: people

| Function | Arguments | Permission |
| --- | --- | --- |
| `generate_payroll` | month; returns run id | payroll / create |
| `set_payroll_adjustments` | line_id, advance_recovered, other_earnings, other_deductions, remarks | payroll / create |
| `approve_payroll` | run_id | payroll / approve |
| `post_salary_payment` | id | payroll / create |
| `cancel_salary_payment` | id, reason | payroll / cancel |
| `post_employee_advance` | id | payroll / create |
| `cancel_employee_advance` | id, reason | payroll / cancel |

Maintenance jobs post nothing. The Pay button on a job creates a draft expense
voucher with `maintenance_job_id` set and category Maintenance.

## 3. What each document posts

`+` and `-` are the sign of the row. Party ledger: debit means the party owes us
more or we owe it less.

| Document | Party ledger | Stock ledger | Cash ledger |
| --- | --- | --- | --- |
| Sales invoice | debit grand_total | none | none |
| Dispatch | none | `-` each line, at first-in-first-out cost | none |
| Customer receipt | credit amount | none | money_in amount |
| Customer refund | debit amount | none | money_out amount |
| Cheque bounce | debit amount, dated bounced_on | none | money_out amount, dated bounced_on |
| Invoice write-off | credit amount | none | none |
| Sales return | credit grand_total | `+` restocked lines, at the cost they left at | none |
| Purchase bill | credit grand_total | `+` stocked lines, at landed cost | none |
| Supplier payment | debit amount | none | money_out amount |
| Supplier refund | credit amount | none | money_in amount |
| Purchase return | debit grand_total | `-` returned lines | none |
| Stock adjustment | none | `+` or `-` each line | none |
| Production batch | none | `-` materials, `+` good output, `+` rejects | none |
| Expense | none | none | money_out amount |
| Account transfer | none | none | money_out from one account, money_in to the other |
| Other cash entry | none | none | money_in or money_out |
| Employee advance | none | none | money_out amount |
| Salary payment | none | none | money_out amount |
| Opening invoice or bill | debit or credit, type `opening` | none | none |
| Opening receipt or payment | credit or debit, type `opening` | none | none |
| Opening stock (adjustment, reason opening) | none | `+`, type `opening` | none |
| Opening cash | none | none | money_in, type `opening` |

## 4. Sales

### 4.1 Sales invoice

Built. Read the function for the exact checks. Points other documents rely on:

- `bill_type` picks the series: `gst` uses INV, `non_gst` uses BOS, opening uses OPN.
- Tax is computed per line, then summed. See `02-gst-rules.md`.
- `grand_total` is rounded to the rupee when `round_invoice_total` is true.
- `due_date` defaults to `doc_date + credit_days` of the customer.
- A zero total is refused (`ZERO_TOTAL`).

### 4.2 Customer receipt

Checks: draft; date rules; period open; customer and account active; when the
mode has `needs_reference`, `reference_no` is required; a cheque needs
`cheque_date`; a cheque dated after today stays a draft (`POST_DATED`).

`kind = 'receipt'`:

1. Insert party ledger: credit `amount`, type `receipt`.
2. Insert cash ledger: money_in `amount`, type `customer_receipt`. Skip when
   `is_opening`, and use party type `opening`.
3. Set `cheque_status = 'pending'` for a cheque.
4. Allocate (see 4.3).

`kind = 'refund'`: `refund_of_id` must be a posted receipt of the same customer
and `amount` may not exceed its unallocated amount. Party ledger debit, type
`customer_refund`. Cash ledger money_out, type `customer_refund`.

Cancel: refused while a posted refund points at it. Delete its allocations,
insert reversing party and cash rows dated `doc_date`, set status cancelled.

Cheque bounce: only for a cheque receipt that is not already bounced. Delete its
allocations. Insert party ledger debit, type `cheque_bounce`, and cash ledger
money_out, both dated `bounced_on` and marked as reversals of the original
rows. Set `cheque_status = 'bounced'`. The document stays posted. The bank's
own charge is entered separately as an other cash entry, head `bank_charges`.

### 4.3 Allocation

- An allocation ties part of a receipt to one invoice of the same customer.
- Automatic order: posted invoices with outstanding above zero, by `due_date`,
  then `doc_date`, then `doc_no`.
- Each amount must be above zero and at most the invoice's outstanding. The sum
  must be at most the receipt's unallocated amount.
- Lock the invoices `for update` in id order before checking.
- Allocation writes no ledger rows: the party ledger was credited by the receipt.
- The unallocated part of a receipt is the customer's credit.

### 4.4 Write-off

`amount` at most the invoice's outstanding. Above `write_off_limit` it needs
`admin / approve`. Add to `written_off`, insert party ledger credit, type
`write_off`. A reason is required.

### 4.5 Dispatch (phase 2)

Checks: customer active; each item stocked and active; quantity fits the unit's
decimals; when `invoice_id` is set, the customer matches and each line names an
`invoice_line_id` of that invoice with the same item; the posted dispatched
quantity of an invoice line plus this line may not exceed the invoiced quantity
(`OVER_DISPATCH`).

Post: `app.stock_out` per line, type `dispatch`, ordered by item and location.

Cancel: `app.stock_reverse` on each of its ledger rows. Refused when a posted
sales return has restocked goods from the same invoice.

A challan posted without an invoice shows as "to be billed". `link_dispatch`
ties it to an invoice later: it sets `invoice_id` and each line's
`invoice_line_id` by matching the item, under the same over-dispatch check.
These are the only fields of a posted dispatch that may change.

### 4.6 Sales return (phase 2)

Checks: `bill_type` and `is_interstate` are copied from the invoice; each line
names an `invoice_line_id`; returned quantity so far plus this line may not
exceed the invoiced quantity.

Compute per line:

- `rate` = invoice line `taxable_value / qty`, rounded to 4 decimals.
- Tax at the invoice line's `gst_rate`, split as on the invoice.
- `grand_total` rounded to the rupee.

Post:

1. Party ledger credit `grand_total`, type `sales_return`.
2. For each line with `location_id` set and a stocked item: `app.stock_in`,
   type `sales_return`, with value = quantity × (total cost of the posted
   dispatch rows of that invoice line ÷ their quantity), rounded to 2 decimals.
   A line that was never dispatched cannot be restocked (`NOT_DISPATCHED`).
3. Release allocations: if credit notes + allocations + written off now exceed
   the invoice's `grand_total`, reduce its receipt allocations by the excess,
   newest allocation first. The released money becomes the customer's credit.

## 5. Purchases

### 5.1 Purchase bill

Checks: draft; date rules; period open; supplier active; at least one line;
items active; `has_gst` needs a registered supplier (`SUPPLIER_NOT_REGISTERED`).

Compute:

- `is_interstate` = supplier state differs from the company state.
- Line tax from the line's `gst_rate`, which the user may edit to match the paper bill.
- `round_off` is typed to match the paper bill's total, within ±0.99.
- `due_date` defaults to `doc_date + credit_days`. For a supplier whose
  `msme_category` is micro or small it is capped at `doc_date + msme_max_credit_days`.

Post: party ledger credit `grand_total`, type `bill`.

Stock step (phase 2), for each line whose item is stocked:

- quantity in stock unit = `qty × conv_factor`, rounded to 3 decimals
- landed value = `taxable_value` + share of `other_charges` + the line's tax when
  `itc_eligible` is false
- share of `other_charges` = `round(other_charges × taxable_value ÷ sum of taxable_value, 2)`;
  the last line takes the remainder so the shares add up exactly
- `app.stock_in` at `location_id`, dated `coalesce(received_on, doc_date)`, type `purchase`

Cancel: refused while it has allocations or a posted return, or when any of its
stock layers has been drawn from (`STOCK_USED`: use a purchase return for what is left).

### 5.2 Supplier payment, allocation, write-off

Mirror of 4.2 to 4.4 with the signs reversed: payment is a party ledger debit
and cash ledger money_out. A refund from a supplier is a credit and money_in.

### 5.3 Purchase return (phase 2)

Party ledger debit `grand_total`, type `purchase_return`. Stock leaves from the
bill line's own layer when `bill_line_id` is set and that layer still holds the
quantity; otherwise first-in-first-out. Release payment allocations as in 4.6 step 3.

## 6. Expenses and cash

### 6.1 Expense voucher

`post_expense`:

1. Checks: draft; date rules; period open; account active; reference when the
   mode needs one; the day is not closed for that account (`DAY_CLOSED`, unless
   the user has `admin / approve`).
2. If `amount > expense_approval_threshold` and the user lacks `expenses / approve`:
   set `approval_status = 'pending'`, leave it a draft, return null.
3. Otherwise post: number from EXP, cash ledger money_out `amount`, type `expense`.

`approve_expense`: pending only. Stamp the approver, then post as in step 3.
`reject_expense`: pending only, reason required. It stays a draft; editing it
sets `approval_status` back to `not_required`.

Cash check: for an account of type `cash`, if the balance after the payment
would be below zero, refuse with `CASH_SHORT` when `block_negative_cash` is true.

### 6.2 Close day

`close_cash_day(account_id, close_date, counted_balance, reason)`:

- The account must be of type `cash`.
- `system_balance` = sum of that account's cash ledger rows dated on or before `close_date`.
- Insert the `cash_day_closes` row. A reason is required when the two differ.
- The difference is not posted automatically. The Owner corrects it with an
  other cash entry.
- After a close, posting or cancelling an entry on that account dated on or
  before `close_date` needs `admin / approve`.

### 6.3 Transfer and other cash entry

Transfer: cash ledger money_out on `from_account_id` and money_in on
`to_account_id`, both type `transfer`, same amount and date.

Other cash entry: one row, money_in or money_out by `direction`, type `other`,
`description` = the head. These rows never reach the P&L.

## 7. Stock (phase 2)

Valuation is first-in-first-out by layers. Stock cannot go below zero.

### 7.1 `app.stock_in`

1. Refuse an item that is not stocked. Quantity above zero and within the
   unit's decimals. Value zero or above.
2. Insert the `stock_balances` row if missing, then lock it `for update`.
3. Insert the stock ledger row: `+qty`, `rate = round(value / qty, 4)`, `+value`.
4. Insert the layer: `received_on` = the date, `seq` = the ledger row's `seq`,
   quantities and values both set to the received figures.
5. Add quantity and value to the balance.

### 7.2 `app.stock_out`

1. Lock the balance row. If `qty_on_hand < qty`, refuse with
   `INSUFFICIENT_STOCK` and say how much is available.
2. Read the open layers of the item and location with `received_on <=` the
   issue date, ordered by `received_on`, then `seq`, `for update`.
3. Walk them until the quantity is met. From each layer take
   `take = least(qty_remaining, still_needed)` and
   - if `take = qty_remaining`: value = `value_remaining`
   - else: value = `least(round(take × value_remaining ÷ qty_remaining, 2), value_remaining)`

   Reduce the layer's `qty_remaining` and `value_remaining` by what was taken.
4. If quantity is still needed after the last layer, refuse with
   `INSUFFICIENT_STOCK_ON_DATE`: the stock that existed on that date has since
   been used.
5. Insert the stock ledger row: `-qty`, `rate = round(total ÷ qty, 4)`, `-total`.
6. Insert one `stock_layer_issues` row per layer used.
7. Subtract quantity and value from the balance. Return the total value.

Because the last unit of a layer takes whatever value is left, the layer values
always add up to the ledger exactly. There is no rounding drift.

### 7.3 `app.stock_reverse`

- A reversal row cannot itself be reversed.
- Reversing an issue: for each of its `stock_layer_issues` rows, add the
  quantity and value back to that layer. Insert a ledger row with the opposite
  sign, `is_reversal`, `reverses_id`, the original date. Add back to the balance.
- Reversing a receipt: its layer must be untouched (`qty_remaining =
  qty_received`), otherwise `STOCK_USED`. Set the layer's remaining quantity and
  value to zero. Insert the opposite ledger row. Subtract from the balance.

### 7.4 Back-dated entries

There is no re-costing of entries already posted.

- A back-dated **receipt** becomes a layer with its own, earlier date. Issues
  already posted keep their cost. From now on that layer is drawn first, because
  it is the oldest.
- A back-dated **issue** may draw only from layers received on or before its
  date. If those are used up, it is refused (7.2 step 4).
- Nothing can be dated into a locked month.

### 7.5 Stock adjustment

Needs `stock / approve`. For each line: `diff_qty > 0` is `app.stock_in` with
value `round(diff_qty × rate, 2)`, type `adjustment` (or `opening` when the
reason is opening). `diff_qty < 0` is `app.stock_out`. With `to_location_id`
set it is a move: stock out of `location_id`, then stock in to `to_location_id`
with the same value, both type `transfer`.

### 7.6 Production batch

1. Checks: product is a stocked finished or semi-finished item; at least one
   consumption line; quantities fit their units.
2. For each consumption line, ordered by item and location: `app.stock_out`,
   type `production_issue`. Store the value in `amount` and
   `round(amount / qty, 4)` in `rate`.
3. `material_cost` = sum of the amounts.
4. If `good_qty > 0`: `app.stock_in` of `good_qty` at `output_location_id` with
   value `material_cost`, type `production_output`. `unit_cost =
   round(material_cost / good_qty, 4)`.
5. If `rejected_qty > 0`: `app.stock_in` of `rejected_qty` at
   `rejected_location_id`, type `rejection`, with value 0. If `good_qty = 0` the
   rejected stock takes the whole `material_cost` instead.
6. Flag, without refusing, when a material's use differs from
   `bom qty_per_output × produced_qty ÷ output_qty` by more than
   `bom_variance_alert_pct`.

Cancel: reverse the output rows first (they must be untouched), then the issues.

## 8. People (phase 3)

### 8.1 `generate_payroll(month)`

Allowed while no run exists for the month or the run is a draft. It replaces the
draft lines.

- Covers every employee employed on at least one day of the month.
- Employment days run from `max(month start, joined_on)` to `min(month end, left_on)`.
- Every employment day needs an attendance row, otherwise refuse with
  `ATTENDANCE_MISSING` and list the gaps.
- The rate for a day is the `employee_rates` row with the latest
  `effective_from` on or before it.

| Pay type | Payable days | Basic pay |
| --- | --- | --- |
| Monthly | employment days − absent − unpaid_leave − ½ × half_day | sum over payable days of day weight × that day's rate ÷ days in month, rounded once at the end |
| Daily | present + paid_leave + ½ × half_day | sum over those days of day weight × that day's rate, rounded once |
| Piece rate | days with piece work | sum of `piece_work.amount` in the month |

Weekly offs, holidays and paid leave are paid days for monthly staff.

Overtime: `ot_hours` = sum of the month's `attendance.ot_hours`. `ot_rate` = the
employee's `ot_rate` when set, otherwise `round(ot_multiplier × hourly wage, 2)`.
Hourly wage = monthly rate ÷ days in month ÷ shift standard hours, or daily
rate ÷ shift standard hours. `ot_pay = round(ot_hours × ot_rate, 2)`.

When overtime is worked out from `in_at` and `out_at`, extra time of 15 to 30
minutes counts as half an hour and more than 30 minutes as a full hour.

Advance: open advance = posted advances − advances recovered in approved runs.
Proposed `advance_recovered` = `least(open advance, gross pay − other_deductions)`.

### 8.2 Approve, pay

`approve_payroll` sets the run to approved. From then on attendance and piece
work of that month cannot change (the database refuses), and corrections are
paid as `other_earnings` in a later month.

`post_salary_payment`: amount at most the line's `net_pay` less what is already
paid. Cash ledger money_out, type `salary`. When every line is fully paid the
run becomes `paid`.

`post_employee_advance`: cash ledger money_out, type `advance`.

## 9. Warnings

Warnings never block. Each form calls `warnings_<document>(id)` before posting
and shows what comes back; the user confirms and posts. Each returns rows of
`(code, params jsonb)`.

| Code | When |
| --- | --- |
| `CREDIT_LIMIT` | Customer balance plus this bill exceeds the credit limit |
| `CUSTOMER_OVERDUE` | The customer has an invoice past its due date |
| `NON_GST_TAXABLE` | A non-GST bill carries a taxable item |
| `CASH_RECEIPT_LIMIT` | Cash from this party today reaches `cash_receipt_limit` |
| `CASH_EXPENSE_LIMIT` | Cash to this payee today passes `cash_expense_limit` (transport: `cash_expense_limit_transport`) |
| `DUPLICATE_REFERENCE` | The same reference number already exists on that account |
| `CASH_SHORT` | A cash payment exceeds cash in hand, when blocking is off |
| `EWAY_BILL_MISSING` | Dispatch value above `eway_bill_threshold` with no e-way bill number |
| `MSME_OVERDUE` | A bill from a micro or small supplier is past its due date |
| `BOM_VARIANCE` | Material use differs from the bill of materials by more than the setting |
| `ZERO_RATE_RECEIPT` | Stock is received at zero cost |
| `WEEKLY_HOURS` | An employee passes `weekly_hours_limit` in a week |
| `QUARTERLY_OT` | An employee passes `quarterly_ot_limit` overtime hours in a quarter |
| `OT_NO_CONSENT` | Overtime is recorded without `ot_consent` |
