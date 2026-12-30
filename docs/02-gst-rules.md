# GST rules

How the system treats GST. Each company says in its profile whether it is
GST-registered (Vinay Pumps is), and each bill is generated as GST or non-GST.

These rules are how the software behaves. They are not tax advice: the company's
chartered accountant confirms rates, HSN codes and which sales may go on a
non-GST bill before go-live.

## 1. Two bill types

| | GST bill | Non-GST bill |
| --- | --- | --- |
| `bill_type` | `gst` | `non_gst` |
| Printed title | Tax Invoice | Bill of Supply |
| Number series | INV/26-27/0001 | BOS/26-27/0001 |
| Tax on lines | By each item's rate | None on any line |
| Ledgers | Same party ledger, same turnover | Same party ledger, same turnover |
| Register | `v_gst_sales_register` | `v_non_gst_register` |

Both types sit in the same books. There is no separate ledger, and both leave
the same audit trail.

Under [section 31 of the CGST Act](https://navimumbai.icai.org/detail/26649.aspx)
a registered person supplying taxable goods issues a tax invoice, and issues a
bill of supply instead for exempted goods or services. So:

- When a non-GST bill carries an item whose `tax_category` is `taxable`, posting
  requires `non_gst_reason` (`NON_GST_REASON_REQUIRED`).
- Every such bill shows in `v_non_gst_register` with `has_taxable_item = true`.
  That list is the accountant's monthly exception report.

## 2. Item setup

| Field | Rule |
| --- | --- |
| `hsn_code` | 4, 6 or 8 digits. Required for a taxable item |
| `tax_category` | `taxable`, `exempt`, `nil_rated` or `non_gst` |
| `gst_rate` | Percent. Must be 0 unless the item is taxable |

Rates in force since 22 September 2025, per
[TaxClue on HSN 8413](https://taxclue.in/hsn-code/8413): power-driven water
pumps and their parts 18%; hand pumps and their parts 5%. The accountant
confirms the rate and HSN code of every item at setup.

Freight, packing and other charges are items of type `charge`, added as lines.
They are taxed like any other line. There is no header-level freight or discount.

## 3. Tax on a sales line

Computed by `post_sales_invoice` at posting, per line, then summed. The line's
`gst_rate` and `hsn_code` are copied from the item and frozen.

```
taxable_value = round(qty × rate, 2) − discount

GST bill, taxable item, same state:
    cgst_amount = round(taxable_value × gst_rate ÷ 200, 2)
    sgst_amount = cgst_amount
GST bill, taxable item, other state:
    igst_amount = round(taxable_value × gst_rate ÷ 100, 2)
Otherwise:
    all three are 0

sum         = Σ taxable_value + Σ cgst + Σ sgst + Σ igst
grand_total = round(sum, 0)        when round_invoice_total is true
round_off   = grand_total − sum
```

`round()` rounds half away from zero, as PostgreSQL does for `numeric`.

### Same state or other state

- `place_of_supply` = the value typed on the invoice, otherwise the customer's `state_code`.
- `is_interstate` = `place_of_supply` differs from the company's `state_code`.
- A customer must have a `state_code`. A registered customer's `state_code`
  equals the first two digits of its GSTIN; the database checks this.

### Worked examples

Company in Rajasthan (08). Both are checked by `tests/local/smoke.sql`.

**Same state.** 2 pumps at ₹12,450.50 with ₹500 discount, plus freight ₹850, all at 18%.

| Line | Taxable | CGST 9% | SGST 9% |
| --- | --- | --- | --- |
| Pumps | 24,401.00 | 2,196.09 | 2,196.09 |
| Freight | 850.00 | 76.50 | 76.50 |
| Total | 25,251.00 | 2,272.59 | 2,272.59 |

Sum 29,796.18. Grand total **29,796.00**. Round-off −0.18.

**Other state (Gujarat, 24).** 3 pumps at ₹9,999.99 at 18%.

Taxable 29,999.97. IGST 5,399.99. Sum 35,399.96. Grand total **35,400.00**. Round-off +0.04.

## 4. Credit notes (sales returns)

- A credit note follows its invoice: same `bill_type`, same `is_interstate`.
- Each line takes the invoice line's net unit price (`taxable_value ÷ qty`) and
  its frozen `gst_rate`. A later change to the item's rate does not affect it.
- It appears in `v_gst_sales_register` as negative rows.

Example: one of the two pumps above comes back. Net unit price 12,200.50.
CGST 1,098.05, SGST 1,098.05. Sum 14,396.60. Credit note total **14,397.00**.
Round-off +0.40.

## 5. Purchases

| Field | Rule |
| --- | --- |
| `has_gst` | False for a bill from an unregistered supplier: no tax columns |
| `is_interstate` | Supplier's state differs from the company's state |
| Line `gst_rate` | Defaults from the item; editable to match the paper bill |
| `itc_eligible` | True: tax is input credit and stays out of stock cost. False: tax is added to stock cost |
| `round_off` | Typed to match the paper bill's total, within ±0.99 |

Debit notes (purchase returns) follow their bill and appear in
`v_gst_purchase_register` as negative rows.

An expense voucher carries no GST split. A cost on which input credit is to be
claimed is entered as a purchase bill with a `charge` item, not as an expense voucher.

## 6. Registers

| View | Holds | Used for |
| --- | --- | --- |
| `v_gst_sales_register` | One row per line of every posted GST bill; credit notes negative | Outward supplies return |
| `v_gst_purchase_register` | One row per line of every posted bill with GST; debit notes negative | Input credit working |
| `v_hsn_summary` | Outward supplies by month, HSN code and rate | HSN summary |
| `v_non_gst_register` | Every posted non-GST bill, flagged when it has a taxable item | Exception report |

The Reports screen exports each to Excel for the accountant. Cancelled
documents do not appear in any register.

## 7. Numbering

Document numbers follow
[Rule 46(b) of the CGST Rules](https://taxinformation.cbic.gov.in/content/html/tax_repository/gst/rules/cgst_rules/active/chapter6/rule46_v1.00.html):
consecutive, at most 16 characters, letters, digits, hyphen and slash only,
unique within the financial year. `app.next_doc_no` enforces all of it. A
cancelled bill keeps its number.

## 8. Printed bill

A GST bill prints: title Tax Invoice; company name, address and GSTIN; number
and date; customer name, address, GSTIN when registered, and state with code;
place of supply; per line the description, HSN code, quantity, unit, rate,
discount, taxable value, tax rate and tax amounts; totals; round-off; grand
total in figures and words; e-way bill number when present.

A non-GST bill prints the title Bill of Supply, the same party and line details
without any tax columns, and no tax amounts.

Names, addresses and GSTIN come from the values frozen on the invoice at
posting (`bill_to_*`), never from the party master.

## 9. Not built in this version

Each is a known gap, to be raised with the accountant if it applies.

- E-invoice (IRN and QR code) and e-way bill generation through the government
  portals. The e-way bill number is typed on the dispatch.
- Reverse charge, exports, SEZ supplies, composition scheme.
- TDS and TCS.
- GST on advances received.
- Return filing. The registers are exports for the accountant, not filings.

## 10. State codes

Used for `state_code` and `place_of_supply`. Verify this list against the GST
portal before go-live.

| Code | State | Code | State |
| --- | --- | --- | --- |
| 01 | Jammu and Kashmir | 20 | Jharkhand |
| 02 | Himachal Pradesh | 21 | Odisha |
| 03 | Punjab | 22 | Chhattisgarh |
| 04 | Chandigarh | 23 | Madhya Pradesh |
| 05 | Uttarakhand | 24 | Gujarat |
| 06 | Haryana | 26 | Dadra and Nagar Haveli and Daman and Diu |
| 07 | Delhi | 27 | Maharashtra |
| 08 | Rajasthan | 29 | Karnataka |
| 09 | Uttar Pradesh | 30 | Goa |
| 10 | Bihar | 31 | Lakshadweep |
| 11 | Sikkim | 32 | Kerala |
| 12 | Arunachal Pradesh | 33 | Tamil Nadu |
| 13 | Nagaland | 34 | Puducherry |
| 14 | Manipur | 35 | Andaman and Nicobar Islands |
| 15 | Mizoram | 36 | Telangana |
| 16 | Tripura | 37 | Andhra Pradesh |
| 17 | Meghalaya | 38 | Ladakh |
| 18 | Assam | 97 | Other Territory |
| 19 | West Bengal | | |
