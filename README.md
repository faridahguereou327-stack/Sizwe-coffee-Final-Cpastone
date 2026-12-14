# Sizwe-coffee-Final-Cpastone
# Sizwe Coffee (Pty) Ltd: Data Analytics Capstone

**Faridah Grace Guereou | Witle Academy Data Analytics Bootcamp | December 2026**

> *"Find out what is actually happening to this business, then say where the next five million should go."*

## Summary
![Dashboard overview](dashboard_overview.png)
![Dashboard page 2](dashboard_overview_2.png)
![Dashboard page 3](dashboard_overview_3.png)
In FY2025 (1 July 2024 to 30 June 2025) Sizwe Coffee grew revenue 8.8% to **R480.0m**, but gross margin fell from **34.7% to 33.0%** and year-end debtors rose 47% (R60.3m to R88.6m). The management pack could not explain either, because every channel and segment looks much the same on gross margin.

This repository holds the full analysis: the data model, the SQL, the Python notebook, the venture model, the dashboard and the board paper.

### Key findings

| Question | Finding |
|---|---|
| **Why did margin fall?** | Product mix, not discounting. Bulk Commercial (about 20% margin) rose from 25.0% to 33.7% of revenue, which explains 1.68 of the 1.70 points lost. The effective discount rate moved only from 5.76% to 5.84%, and margins within each product line were flat. |
| **Why did cash get tight?** | Slower Wholesale collections. Wholesale is 69.9% of revenue but 99.2% of debtors. Its DSO rose from 70.6 to 95.6 days against 60-day terms, and about R32.7m is tied up beyond terms. |
| **Are credit limits holding?** | No. 243 of 600 Wholesale customers (40%) were over their limit at 30 June 2025, by R30.4m in total. |
| **What does gross margin hide?** | Costs of selling that never reach COGS (field visits, trade promotions, listing fees, distribution and financing). On *contribution after cost to win, service and finance*, Subscription earns 23.1c per R1 of revenue against 20.6c for Wholesale, and about R44.53 per R1 of receivables against R0.79. |
| **Where should the R5m go?** | Fix cash and pricing first, which cost almost nothing. Then release the R5.0m Subscription programme in three gated tranches, with **R1.5m now** and the rest held behind stated gates. |

Full detail, risks and the decision requested are in the [board paper](docs/05_board_paper.pdf).

## Repository contents

| Path | What it is | Phase |
|---|---|---|
| [`docs/01_ERD.drawio`](docs/01_ERD.drawio) | Entity relationship diagram (open in [diagrams.net](https://app.diagrams.net)) | 1 |
| [`docs/01_ERD_scope_notes.md`](docs/01_ERD_scope_notes.md) | Grain of each table, scope, and integrity gaps classified as data-quality problem or business feature | 1 |
| [`sql/02_analysis.sql`](sql/02_analysis.sql) | Every query, commented, in phase order, with expected results | 1 to 4 |
| [`notebooks/03_analysis.ipynb`](notebooks/03_analysis.ipynb) | Python notebook (run, outputs visible) that reproduces every figure in the paper | 1 to 4 |
| [`models/04_model.xlsx`](models/04_model.xlsx) | Venture model with assumptions on their own sheet, plus scenarios | 4 |
| [`dashboard/06_dashboard.pbix`](dashboard/06_dashboard.pbix) | Power BI supporting pack (needs Power BI Desktop) | 5 |
| [`docs/05_board_paper.pdf`](docs/05_board_paper.pdf) | Four-page board paper | 5 |
07_presentation.powerpoint

## The analysis, by phase

1. **Understand the business.** Control total proved first: FY2025 revenue of R480,000,023.35 ties in the sales lines and the General Ledger, and the whole-dataset sales lines tie to the AR ledger (R921,000,020.82). The data was profiled for row counts, date ranges, missing values and integrity gaps.
2. **Diagnose the margin.** The method works from the whole to the part (total, channel, product line), tests discounting explicitly, and decomposes the 1.7 points into a mix effect (about -1.68pp) and a rate effect (about 0.00pp).
3. **Follow the cash.** Year-end debtors, DSO, ageing and credit limits. A volume versus slower-collection split of the debtors increase, and a map of the selling costs that sit outside COGS.
4. **Build the venture case.** The comparison measure is contribution after the cost to win, service and finance. It is followed by the size of the prize, the constraint (demand, not capacity or cash), the risks, each tied to a figure from the data, and the staged ask.

## Data-quality notes

The data model joins cleanly: there are no orphan orders, lines or products, and no channel conflicts. The gaps that remain are:

| Gap | Classification |
|---|---|
| 3,498 AR invoices with no settlement date | Business feature (unpaid invoices) |
| 23 AP payments (R3.72m) with no matching invoice | Unresolved: 14 debit orders, 9 EFTs |
| GL debits exceed credits by R14,819.95 | Data quality: needs reconciliation |
| 102 of 800 Subscription customers onboarded after their first invoice | Data quality: onboarding dates unreliable |
| Trade promotions and listing fees (R12.94m) do not reconcile to the GL (R7.13m booked) | Business feature, but the ledgers need reconciling |

See [`docs/01_ERD_scope_notes.md`](docs/01_ERD_scope_notes.md) for the full table.

## How to reproduce

**Data.** The Sizwe Coffee dataset is supplied by Witle Academy and is **not included in this repository**. Place the CSV files in a local folder.

**SQL.** `sql/02_analysis.sql` is written in standard SQL against tables prefixed `sizwe_`. Date literals use `DATE 'YYYY-MM-DD'`, so adjust them for your database engine. Run the blocks in order. It creates two views, `v_sales` and `v_ar_ye`, which later queries depend on. Expected values are in the comments beside each query.

**Notebook.** Requires Python 3 with `pandas`, `numpy` and `matplotlib`.

```bash
pip install pandas numpy matplotlib jupyter
jupyter notebook notebooks/03_analysis.ipynb
```

Set the `DATA` variable in the first code cell to the folder holding the CSV files, then run all cells.

**Model.** Open `models/04_model.xlsx` in Excel. All assumptions are on the Assumptions sheet and everything else is driven from it.

**Dashboard.** Open `dashboard/06_dashboard.pbix` in Power BI Desktop. You will need to re-point the data source to your local copy of the CSVs.

## Limitations

Some points could not be proven from the data, and the board paper says so:

- Shared marketing, distribution and interest are not split by channel in the ledger, so the contribution figures are **indicative**. The Subscription margin lead reverses if its delivery cost per rand is about 1.5 times Wholesale's.
- Bulk Commercial price sensitivity is not in the data.
- The Subscription acquisition pace (400 accounts in 18 months) is about three times the historical rate of about 7 a month. This is the main unproven assumption, which is why the programme is staged.
- No bank statements exist, so the link between slow debtors and the two overdraft draws is consistent with the data but unproven.

## Tools

SQL · Python (pandas, numpy, matplotlib) · Excel · Power BI · diagrams.net

---
*Prepared for the Witle Academy Data Analytics Capstone assessment. Sizwe Coffee (Pty) Ltd and its dataset are a fictional case study supplied by Witle Academy.*
