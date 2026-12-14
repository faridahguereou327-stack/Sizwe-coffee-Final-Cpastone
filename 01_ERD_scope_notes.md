# 01 ERD: scope notes and grain

Diagram: `01_ERD.drawio` (open in diagrams.net). Primary keys, foreign keys and cardinality are on the diagram. Notes below cover scope and the one-sentence grain of each table.

## Tables used, and why
| Table | Grain (one row per ...) | Used for |
|---|---|---|
| sales_orders | customer order | channel, order date, FY assignment |
| sales_lines | product line within an order (order_id + line_no) | revenue, COGS, discount; control total R480,000,023.35 |
| products | SKU | product line, list price |
| customers | customer account | channel, terms, credit limit, onboarding date |
| reps / rep_visits | sales rep / rep visit to a customer | cost to serve Wholesale (4,700 visits, 28% no order) |
| ar_ledger | customer invoice (joins to customers only; no order_id) | debtors, DSO, ageing, credit limits |
| gl_transactions / chart_of_accounts / cost_centres | financial posting / account / cost centre | costs outside gross margin, interest, revenue tie-out |
| listing_fees / trade_promotions | customer-period fee / promotion | off-invoice spend by channel (all Wholesale) |
| roast_batches | roast batch | capsule capacity headroom |
| employees | employee | Subscription sales headcount (service ratio) |
| ap_invoices / ap_payments | supplier invoice / supplier payment | integrity check only (23 unmatched payments) |

## Tables left out, and why
budget, fx_rates, purchase_orders, stock_on_hand, vendors: they do not bear on the margin, cash and investment questions. Safety, training and shift data were not in the dataset supplied.

## Integrity gaps (data-quality problem or feature of the business?)
| Gap | Result | Classification |
|---|---|---|
| Orphan orders, lines, products, channel conflicts | none found | clean |
| AR invoices with no settlement date | 3,498 | feature: unpaid invoices, assessed against due dates |
| AP payments with no matching invoice | 23 (R3.72m): 14 debit orders, 9 EFTs | unresolved: debit orders may be a feature, EFTs a data-quality exception |
| Employees with no exit date | 320 of 366 | feature (still employed) but unproven |
| GL debits minus credits | R14,819.95 | data quality: needs reconciliation |
| Subscription customers onboarded after first invoice | 102 of 800 | data quality: onboarding dates unreliable |
| Trade promotions and listing fees outside sales lines | R12.94m, all Wholesale | feature: off-invoice spend; ledgers do not reconcile to GL (R7.13m booked) |
