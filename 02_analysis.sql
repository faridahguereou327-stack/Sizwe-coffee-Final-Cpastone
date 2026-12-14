-- =============================================================================
-- SIZWE COFFEE (PTY) LTD  |  02_analysis.sql  |  Witle Academy Data Analytics Capstone
-- Every figure is computed from the tables. No result is typed in.
-- Written in standard SQL; date literals use DATE 'YYYY-MM-DD' (change for your engine).
-- values in the comments. If a result differs, the database is right, not the comment.
-- FY2024 = 2023-07-01..2024-06-30 | FY2025 = 2024-07-01..2025-06-30
-- Column names follow the ERD. Confirm any that differ in your copy.
-- =============================================================================

-- Reusable view: one row per sales line with fiscal year and channel -----------
CREATE VIEW v_sales AS
SELECT so.order_id, so.order_date, so.customer_id, so.channel,
       CASE WHEN so.order_date BETWEEN DATE '2023-07-01' AND DATE '2024-06-30' THEN 'FY2024'
            WHEN so.order_date BETWEEN DATE '2024-07-01' AND DATE '2025-06-30' THEN 'FY2025' END AS fy,
       sl.line_no, sl.sku, p.product_line, sl.units, sl.unit_price, sl.discount_pct,
       sl.line_revenue, sl.cogs
FROM sizwe_sales_orders so
JOIN sizwe_sales_lines  sl ON sl.order_id = so.order_id
JOIN sizwe_products     p  ON p.sku = sl.sku;

-- =============================================================================
-- PHASE 1: UNDERSTAND THE BUSINESS
-- =============================================================================

-- 1.0 CONTROL TOTAL. Expected: FY2025 = 480000023.35. Prove this before anything else.
-- If it does not tie, check order status filters (e.g. cancelled orders) first.
SELECT fy, ROUND(SUM(line_revenue),2) AS revenue,
       480000023.35 AS control_total_fy2025,
       ROUND(SUM(line_revenue),2) - 480000023.35 AS difference
FROM v_sales WHERE fy = 'FY2025' GROUP BY fy;

-- 1.0b Whole-dataset reconciliation: sales lines vs AR invoices. Expected: both 921000020.82
SELECT (SELECT ROUND(SUM(line_revenue),2) FROM sizwe_sales_lines)  AS sales_lines_total,
       (SELECT ROUND(SUM(invoice_amount),2) FROM sizwe_ar_ledger) AS ar_invoice_total;

-- 1.1 ROW COUNTS (tables used in the analysis)
SELECT 'sales_orders' AS tbl, COUNT(*) AS n FROM sizwe_sales_orders
UNION ALL SELECT 'sales_lines', COUNT(*) FROM sizwe_sales_lines
UNION ALL SELECT 'products', COUNT(*) FROM sizwe_products
UNION ALL SELECT 'customers', COUNT(*) FROM sizwe_customers
UNION ALL SELECT 'reps', COUNT(*) FROM sizwe_reps
UNION ALL SELECT 'rep_visits', COUNT(*) FROM sizwe_rep_visits
UNION ALL SELECT 'ar_ledger', COUNT(*) FROM sizwe_ar_ledger
UNION ALL SELECT 'gl_transactions', COUNT(*) FROM sizwe_gl_transactions
UNION ALL SELECT 'chart_of_accounts', COUNT(*) FROM sizwe_chart_of_accounts
UNION ALL SELECT 'cost_centres', COUNT(*) FROM sizwe_cost_centres
UNION ALL SELECT 'listing_fees', COUNT(*) FROM sizwe_listing_fees
UNION ALL SELECT 'trade_promotions', COUNT(*) FROM sizwe_trade_promotions
UNION ALL SELECT 'roast_batches', COUNT(*) FROM sizwe_roast_batches
UNION ALL SELECT 'ap_invoices', COUNT(*) FROM sizwe_ap_invoices
UNION ALL SELECT 'ap_payments', COUNT(*) FROM sizwe_ap_payments
UNION ALL SELECT 'employees', COUNT(*) FROM sizwe_employees;

-- 1.2 KEY UNIQUENESS (grain check). Every query below should return zero rows.
SELECT 'products.sku' AS key_name, sku AS v, COUNT(*) AS n FROM sizwe_products GROUP BY sku HAVING COUNT(*) > 1
UNION ALL SELECT 'customers.customer_id', customer_id, COUNT(*) FROM sizwe_customers GROUP BY customer_id HAVING COUNT(*) > 1
UNION ALL SELECT 'sales_orders.order_id', order_id, COUNT(*) FROM sizwe_sales_orders GROUP BY order_id HAVING COUNT(*) > 1
UNION ALL SELECT 'ar_ledger.invoice_no', invoice_no, COUNT(*) FROM sizwe_ar_ledger GROUP BY invoice_no HAVING COUNT(*) > 1
UNION ALL SELECT 'gl.transaction_id', transaction_id, COUNT(*) FROM sizwe_gl_transactions GROUP BY transaction_id HAVING COUNT(*) > 1;
SELECT order_id, line_no, COUNT(*) AS n FROM sizwe_sales_lines GROUP BY order_id, line_no HAVING COUNT(*) > 1;  -- composite key

-- 1.3 DATE RANGES
SELECT 'sales_orders' AS tbl, MIN(order_date) AS min_d, MAX(order_date) AS max_d FROM sizwe_sales_orders
UNION ALL SELECT 'ar_ledger.invoice_date', MIN(invoice_date), MAX(invoice_date) FROM sizwe_ar_ledger
UNION ALL SELECT 'gl_transactions', MIN(transaction_date), MAX(transaction_date) FROM sizwe_gl_transactions
UNION ALL SELECT 'rep_visits', MIN(visit_date), MAX(visit_date) FROM sizwe_rep_visits
UNION ALL SELECT 'roast_batches', MIN(roast_date), MAX(roast_date) FROM sizwe_roast_batches;

-- 1.4 MISSING VALUES in the columns the analysis depends on
SELECT SUM(CASE WHEN settlement_date IS NULL THEN 1 ELSE 0 END) AS ar_no_settlement_date,  -- expected 3,498
       SUM(CASE WHEN due_date IS NULL THEN 1 ELSE 0 END)        AS ar_no_due_date,
       COUNT(*) AS ar_rows
FROM sizwe_ar_ledger;

-- 1.5 INTEGRITY GAPS. Each is labelled: DATA QUALITY, BUSINESS FEATURE or UNRESOLVED.
-- 1.5.1 Orders without lines / lines without orders / lines without product -> DATA QUALITY if any
SELECT (SELECT COUNT(*) FROM sizwe_sales_lines sl LEFT JOIN sizwe_sales_orders so ON so.order_id = sl.order_id WHERE so.order_id IS NULL) AS lines_without_order,
       (SELECT COUNT(*) FROM sizwe_sales_orders so LEFT JOIN sizwe_sales_lines sl ON sl.order_id = so.order_id WHERE sl.order_id IS NULL) AS orders_without_lines,
       (SELECT COUNT(*) FROM sizwe_sales_lines sl LEFT JOIN sizwe_products p ON p.sku = sl.sku WHERE p.sku IS NULL) AS lines_without_product;
-- 1.5.2 AR invoices with no customer -> DATA QUALITY if any. (AR joins to customers, never to orders: it has no order_id.)
SELECT COUNT(*) AS ar_without_customer FROM sizwe_ar_ledger a LEFT JOIN sizwe_customers c ON c.customer_id = a.customer_id WHERE c.customer_id IS NULL;
-- 1.5.3 Order channel vs customer channel -> DATA QUALITY if any rows (decides which channel field to trust)
SELECT COUNT(*) AS channel_mismatch FROM sizwe_sales_orders so JOIN sizwe_customers c ON c.customer_id = so.customer_id WHERE so.channel <> c.channel;
-- 1.5.4 AP payments whose invoice reference matches no AP invoice. Expected 23 rows, R3.72m (14 Debit Order, 9 EFT).
-- UNRESOLVED: debit orders may be a business feature; EFTs with no invoice are a data-quality exception until Accounts Payable confirms.
-- (ERD shows ap_payments.invoice_id; this joins on invoice_no. Use whichever column exists.)
SELECT COUNT(*) AS unmatched_payments, ROUND(SUM(p.amount),2) AS unmatched_value
FROM sizwe_ap_payments p LEFT JOIN sizwe_ap_invoices i ON i.invoice_no = p.invoice_no WHERE i.invoice_no IS NULL;
SELECT p.payment_method, COUNT(*) AS n, ROUND(SUM(p.amount),2) AS value
FROM sizwe_ap_payments p LEFT JOIN sizwe_ap_invoices i ON i.invoice_no = p.invoice_no WHERE i.invoice_no IS NULL GROUP BY p.payment_method;
-- 1.5.5 Employees with no exit date. Expected 320. BUSINESS FEATURE (still employed) but unproven: missing end date, not proof of active status.
SELECT COUNT(*) AS employees, SUM(CASE WHEN exit_date IS NULL THEN 1 ELSE 0 END) AS no_exit_date FROM sizwe_employees;
-- 1.5.6 GL debits vs credits. Expected difference about R14,819.95. DATA QUALITY: needs reconciliation.
SELECT ROUND(SUM(debit),2) AS debits, ROUND(SUM(credit),2) AS credits, ROUND(SUM(debit)-SUM(credit),2) AS difference FROM sizwe_gl_transactions;
-- 1.5.6b Subscription customers whose onboarded_date is AFTER their first invoice. Expected 102 of 800. DATA QUALITY (onboarding dates unreliable).
SELECT COUNT(*) AS onboarded_after_first_invoice
FROM sizwe_customers c JOIN (SELECT customer_id, MIN(invoice_date) AS first_invoice FROM sizwe_ar_ledger GROUP BY customer_id) f ON f.customer_id = c.customer_id
WHERE c.channel = 'Subscription' AND c.onboarded_date > f.first_invoice;
-- 1.5.7 Trade promotions and listing fees sit outside sales-line revenue and COGS. BUSINESS FEATURE (off-invoice spend), see 2.6.

-- =============================================================================
-- PHASE 2: DIAGNOSE THE MARGIN
-- =============================================================================

-- 2.1 WHOLE BUSINESS. Expected: FY24 R441.00m / 34.69%; FY25 R480.00m / 33.00% (checked against the CSV data)
SELECT fy, ROUND(SUM(line_revenue),2) AS revenue, ROUND(SUM(cogs),2) AS cogs,
       ROUND(SUM(line_revenue)-SUM(cogs),2) AS gross_profit,
       ROUND((SUM(line_revenue)-SUM(cogs))*100.0/SUM(line_revenue),2) AS gm_pct
FROM v_sales WHERE fy IS NOT NULL GROUP BY fy ORDER BY fy;

-- 2.2 BY CHANNEL. Expected FY25: Wholesale about 33.02%, Subscription about 32.96%
SELECT fy, channel, ROUND(SUM(line_revenue),2) AS revenue,
       ROUND((SUM(line_revenue)-SUM(cogs))*100.0/SUM(line_revenue),2) AS gm_pct
FROM v_sales WHERE fy IS NOT NULL GROUP BY fy, channel ORDER BY fy, channel;

-- 2.3 BY PRODUCT LINE with revenue share. Expected Bulk Commercial share 25.02% -> 33.65%, margin about 20%
SELECT fy, product_line, ROUND(SUM(line_revenue),2) AS revenue,
       ROUND(SUM(line_revenue)*100.0/SUM(SUM(line_revenue)) OVER (PARTITION BY fy),2) AS revenue_share_pct,
       ROUND((SUM(line_revenue)-SUM(cogs))*100.0/SUM(line_revenue),2) AS gm_pct
FROM v_sales WHERE fy IS NOT NULL GROUP BY fy, product_line ORDER BY fy, product_line;

-- 2.4 DISCOUNT TEST. Effective discount = (gross value - revenue) / gross value. Expected 5.76% -> 5.84%
SELECT fy, ROUND(SUM(units*unit_price),2) AS gross_value, ROUND(SUM(units*unit_price)-SUM(line_revenue),2) AS discount_value,
       ROUND((SUM(units*unit_price)-SUM(line_revenue))*100.0/SUM(units*unit_price),2) AS effective_discount_pct
FROM v_sales WHERE fy IS NOT NULL GROUP BY fy ORDER BY fy;

-- 2.4b DISCOUNT BY PRODUCT LINE, FY2025. Expected: Bulk Commercial 6.30%, other lines about 5.61% (Bulk is the most discounted line)
SELECT product_line, ROUND(SUM(units*unit_price),2) AS gross_value, ROUND(SUM(line_revenue),2) AS revenue,
       ROUND((SUM(units*unit_price)-SUM(line_revenue))*100.0/SUM(units*unit_price),2) AS effective_discount_pct
FROM v_sales WHERE fy='FY2025' GROUP BY product_line ORDER BY effective_discount_pct DESC;

-- 2.5 MARGIN DECOMPOSITION: mix effect vs rate effect. Expected mix about -1.68pp, rate about 0.00pp
WITH pl AS (
  SELECT product_line,
         SUM(CASE WHEN fy='FY2024' THEN line_revenue END) AS r24, SUM(CASE WHEN fy='FY2025' THEN line_revenue END) AS r25,
         SUM(CASE WHEN fy='FY2024' THEN cogs END) AS c24,         SUM(CASE WHEN fy='FY2025' THEN cogs END) AS c25
  FROM v_sales WHERE fy IS NOT NULL GROUP BY product_line),
tot AS (SELECT SUM(r24) AS t24, SUM(r25) AS t25 FROM pl),
calc AS (
  SELECT pl.product_line, r24/t24 AS s24, r25/t25 AS s25, (r24-c24)/r24 AS m24, (r25-c25)/r25 AS m25
  FROM pl CROSS JOIN tot)
SELECT product_line,
       ROUND((s25-s24)*m24*100,3) AS mix_effect_pp,     -- change in share x old margin
       ROUND(s25*(m25-m24)*100,3) AS rate_effect_pp     -- new share x change in margin
FROM calc
UNION ALL
SELECT 'TOTAL', ROUND(SUM((s25-s24)*m24)*100,3), ROUND(SUM(s25*(m25-m24))*100,3) FROM calc;

-- 2.6 OFF-INVOICE COMMERCIAL SPEND (outside revenue and COGS). Expected FY25 about R5.73m + R7.21m
SELECT 'FY2024' AS fy, (SELECT SUM(cost) FROM sizwe_trade_promotions WHERE start_date BETWEEN DATE '2023-07-01' AND DATE '2024-06-30') AS trade_promos,
       (SELECT SUM(fee) FROM sizwe_listing_fees WHERE period BETWEEN DATE '2023-07-01' AND DATE '2024-06-30') AS listing_fees
UNION ALL
SELECT 'FY2025', (SELECT SUM(cost) FROM sizwe_trade_promotions WHERE start_date BETWEEN DATE '2024-07-01' AND DATE '2025-06-30'),
       (SELECT SUM(fee) FROM sizwe_listing_fees WHERE period BETWEEN DATE '2024-07-01' AND DATE '2025-06-30');

-- 2.7 OFF-INVOICE SPEND BY CUSTOMER CHANNEL. Expected: 100% Wholesale (FY25 trade promotions R5.73m, listing fees R7.21m)
SELECT c.channel, ROUND(SUM(t.cost),2) AS trade_promotions_fy25
FROM sizwe_trade_promotions t JOIN sizwe_customers c ON c.customer_id = t.customer_id
WHERE t.start_date BETWEEN DATE '2024-07-01' AND DATE '2025-06-30' GROUP BY c.channel;
SELECT c.channel, ROUND(SUM(l.fee),2) AS listing_fees_fy25
FROM sizwe_listing_fees l JOIN sizwe_customers c ON c.customer_id = l.customer_id
WHERE l.period BETWEEN '2024-07' AND '2025-06' GROUP BY c.channel;

-- =============================================================================
-- PHASE 3: FOLLOW THE CASH
-- =============================================================================

-- View: invoices outstanding at each year-end (full invoice amount; the ledger has no partial settlements)
CREATE VIEW v_ar_ye AS
SELECT ye.fy, ye.ye_date, c.channel, a.customer_id, a.invoice_no, a.invoice_date, a.due_date, a.invoice_amount,
       CASE WHEN a.due_date < ye.ye_date THEN 1 ELSE 0 END AS is_overdue,
       (ye.ye_date - a.due_date) AS days_past_due
FROM sizwe_ar_ledger a
JOIN sizwe_customers c ON c.customer_id = a.customer_id
JOIN (SELECT 'FY2024' AS fy, DATE '2024-06-30' AS ye_date UNION ALL SELECT 'FY2025', DATE '2025-06-30') ye
  ON a.invoice_date <= ye.ye_date AND (a.settlement_date IS NULL OR a.settlement_date > ye.ye_date);

-- 3.1 YEAR-END RECEIVABLES AND DSO BY CHANNEL. Expected FY25 AR: Wholesale R87.85m, Subscription R0.75m
-- Expected DSO FY25: Wholesale 95.59, Subscription 1.90 (FY24: 70.60, 1.88)
WITH ar AS (SELECT fy, channel, SUM(invoice_amount) AS ar FROM v_ar_ye GROUP BY fy, channel),
     rev AS (SELECT fy, channel, SUM(line_revenue) AS revenue FROM v_sales WHERE fy IS NOT NULL GROUP BY fy, channel)
SELECT ar.fy, ar.channel, ROUND(ar.ar,2) AS year_end_ar, ROUND(rev.revenue,2) AS revenue,
       ROUND(ar.ar/rev.revenue*365,2) AS dso_days
FROM ar JOIN rev ON rev.fy = ar.fy AND rev.channel = ar.channel ORDER BY ar.fy, ar.channel;

-- 3.2 AVERAGE DAYS TO SETTLE (settled invoices only). Expected FY25: Wholesale 84.13, Subscription 3.85
SELECT CASE WHEN a.invoice_date BETWEEN DATE '2023-07-01' AND DATE '2024-06-30' THEN 'FY2024'
            WHEN a.invoice_date BETWEEN DATE '2024-07-01' AND DATE '2025-06-30' THEN 'FY2025' END AS fy,
       c.channel, COUNT(*) AS settled_invoices, ROUND(AVG(a.settlement_date - a.invoice_date),2) AS avg_days_to_settle
FROM sizwe_ar_ledger a JOIN sizwe_customers c ON c.customer_id = a.customer_id
WHERE a.settlement_date IS NOT NULL AND a.invoice_date BETWEEN DATE '2023-07-01' AND DATE '2025-06-30'
GROUP BY 1, 2 ORDER BY 1, 2;

-- 3.3 OVERDUE. Expected FY25: R25.90m = 29.24% of AR (FY24: R5.10m = 8.45%)
SELECT fy, ROUND(SUM(invoice_amount),2) AS outstanding_ar,
       ROUND(SUM(CASE WHEN is_overdue=1 THEN invoice_amount ELSE 0 END),2) AS overdue_ar,
       ROUND(SUM(CASE WHEN is_overdue=1 THEN invoice_amount ELSE 0 END)*100.0/SUM(invoice_amount),2) AS overdue_pct
FROM v_ar_ye GROUP BY fy ORDER BY fy;

-- 3.4 AGEING, FY2025 by channel
SELECT channel,
  ROUND(SUM(CASE WHEN is_overdue=0 THEN invoice_amount ELSE 0 END),2) AS not_yet_due,
  ROUND(SUM(CASE WHEN days_past_due BETWEEN 1 AND 30 THEN invoice_amount ELSE 0 END),2) AS d1_30,
  ROUND(SUM(CASE WHEN days_past_due BETWEEN 31 AND 60 THEN invoice_amount ELSE 0 END),2) AS d31_60,
  ROUND(SUM(CASE WHEN days_past_due BETWEEN 61 AND 90 THEN invoice_amount ELSE 0 END),2) AS d61_90,
  ROUND(SUM(CASE WHEN days_past_due > 90 THEN invoice_amount ELSE 0 END),2) AS d90_plus
FROM v_ar_ye WHERE fy='FY2025' GROUP BY channel;

-- 3.5 WHO OWES THE MONEY: top 15 Wholesale debtors, FY2025 (route from figure to customer)
SELECT customer_id, ROUND(SUM(invoice_amount),2) AS ar, ROUND(SUM(CASE WHEN is_overdue=1 THEN invoice_amount ELSE 0 END),2) AS overdue
FROM v_ar_ye WHERE fy='FY2025' AND channel='Wholesale' GROUP BY customer_id ORDER BY ar DESC FETCH FIRST 15 ROWS ONLY;

-- 3.6 COSTS OUTSIDE GROSS MARGIN BY COST CENTRE AND ACCOUNT, FY2025 (debits less credits)
-- Expected: CC-400/6000 R9.17m, CC-410/6000 R3.66m, CC-320 R25.92m, CC-500 R4.68m + R2.46m + R4.25m. Total R50.14m
SELECT g.cost_centre, g.account_code, coa.account_name, ROUND(SUM(g.debit - g.credit),2) AS fy25_cost
FROM sizwe_gl_transactions g JOIN sizwe_chart_of_accounts coa ON coa.account_code = g.account_code
WHERE g.transaction_date BETWEEN DATE '2024-07-01' AND DATE '2025-06-30'
  AND g.cost_centre IN ('CC-320','CC-400','CC-410','CC-500')
GROUP BY g.cost_centre, g.account_code, coa.account_name ORDER BY g.cost_centre, g.account_code;

-- 3.7 INTEREST EXPENSE, FY2025. Expected about R5.71m. Confirm the account name matches before relying on this.
SELECT g.account_code, coa.account_name, ROUND(SUM(g.debit - g.credit),2) AS fy25_interest
FROM sizwe_gl_transactions g JOIN sizwe_chart_of_accounts coa ON coa.account_code = g.account_code
WHERE g.transaction_date BETWEEN DATE '2024-07-01' AND DATE '2025-06-30' AND LOWER(coa.account_name) LIKE '%interest%'
GROUP BY g.account_code, coa.account_name;

-- 3.9 CREDIT LIMITS: Wholesale customers whose year-end balance exceeds their credit limit.
-- Expected FY2025: 243 of 600 customers, R30.38m over limit; Halvane Retail Group (C-00001) owes R10.69m against a R6.0m limit.
SELECT COUNT(*) AS customers_over_limit, ROUND(SUM(bal.ar - c.credit_limit),2) AS excess_over_limit, ROUND(SUM(bal.ar),2) AS debtors_held
FROM (SELECT customer_id, SUM(invoice_amount) AS ar FROM v_ar_ye WHERE fy='FY2025' GROUP BY customer_id) bal
JOIN sizwe_customers c ON c.customer_id = bal.customer_id
WHERE c.channel = 'Wholesale' AND bal.ar > c.credit_limit;
SELECT c.customer_id, c.trading_name, c.credit_limit, ROUND(bal.ar,2) AS balance, ROUND(bal.ar/c.credit_limit,2) AS multiple_of_limit
FROM (SELECT customer_id, SUM(invoice_amount) AS ar FROM v_ar_ye WHERE fy='FY2025' GROUP BY customer_id) bal
JOIN sizwe_customers c ON c.customer_id = bal.customer_id WHERE c.channel='Wholesale' AND bal.ar > c.credit_limit
ORDER BY bal.ar - c.credit_limit DESC FETCH FIRST 10 ROWS ONLY;

-- 3.8 REP VISITS: which channel the visits serve and what they cost per visit (cost from GL, not a typed budget)
WITH v AS (
  SELECT c.channel, rv.outcome, COUNT(*) AS visits
  FROM sizwe_rep_visits rv JOIN sizwe_customers c ON c.customer_id = rv.customer_id
  WHERE rv.visit_date BETWEEN DATE '2024-07-01' AND DATE '2025-06-30' GROUP BY c.channel, rv.outcome),
cost AS (SELECT SUM(debit-credit) AS cc400 FROM sizwe_gl_transactions
         WHERE cost_centre='CC-400' AND transaction_date BETWEEN DATE '2024-07-01' AND DATE '2025-06-30')
SELECT v.channel, v.outcome, v.visits,
       ROUND(cost.cc400 / (SELECT SUM(visits) FROM v WHERE channel='Wholesale'),2) AS cc400_cost_per_wholesale_visit
FROM v CROSS JOIN cost ORDER BY v.channel, v.visits DESC;
-- Note: CC-400 is the Wholesale sales cost centre; the per-visit cost applies to Wholesale rows only.

-- =============================================================================
-- PHASE 4: BUILD THE VENTURE CASE
-- =============================================================================

-- 4.1 CHANNEL CONTRIBUTION AFTER COST TO WIN, SERVICE AND FINANCE (FY2025)
-- Direct: CC-400 salaries -> Wholesale, CC-410 salaries -> Subscription, listing fees (6310) -> Wholesale (every fee is a Wholesale customer).
-- Allocated (stated): CC-500 marketing 6300 + 6000 by revenue share | CC-320 distribution by revenue share (k = 1) | interest by year-end AR.
-- Expected (checked on the CSV data): Wholesale contribution 20.61% of revenue, Subscription 23.14%.
WITH rev AS (SELECT channel, SUM(line_revenue) AS revenue, SUM(line_revenue)-SUM(cogs) AS gp FROM v_sales WHERE fy='FY2025' GROUP BY channel),
ar  AS (SELECT channel, SUM(invoice_amount) AS ar FROM v_ar_ye WHERE fy='FY2025' GROUP BY channel),
gl  AS (SELECT cost_centre, account_code, SUM(debit-credit) AS amt FROM sizwe_gl_transactions
        WHERE transaction_date BETWEEN DATE '2024-07-01' AND DATE '2025-06-30' GROUP BY cost_centre, account_code),
intr AS (SELECT SUM(debit-credit) AS amt FROM sizwe_gl_transactions WHERE account_code = 7000
         AND transaction_date BETWEEN DATE '2024-07-01' AND DATE '2025-06-30'),
tot AS (SELECT SUM(revenue) AS t_rev FROM rev), tar AS (SELECT SUM(ar) AS t_ar FROM ar),
p AS (SELECT
   (SELECT amt FROM gl WHERE cost_centre='CC-400' AND account_code=6000) AS sal_w,
   (SELECT amt FROM gl WHERE cost_centre='CC-410' AND account_code=6000) AS sal_s,
   (SELECT SUM(amt) FROM gl WHERE cost_centre='CC-500' AND account_code IN (6000,6300)) AS shared_mkt,
   (SELECT amt FROM gl WHERE cost_centre='CC-500' AND account_code=6310) AS listing,
   (SELECT SUM(amt) FROM gl WHERE cost_centre='CC-320' AND account_code IN (6010,6020,6200,6210,6220)) AS dist)
SELECT rev.channel, ROUND(rev.revenue,2) AS revenue, ROUND(rev.gp,2) AS gross_profit,
  ROUND(CASE rev.channel WHEN 'Wholesale' THEN p.sal_w + p.listing ELSE p.sal_s END + p.shared_mkt*rev.revenue/tot.t_rev,2) AS cost_to_win,
  ROUND(p.dist*rev.revenue/tot.t_rev,2) AS cost_to_service,
  ROUND(intr.amt*ar.ar/tar.t_ar,2) AS cost_to_finance,
  ROUND(rev.gp - (CASE rev.channel WHEN 'Wholesale' THEN p.sal_w + p.listing ELSE p.sal_s END + p.shared_mkt*rev.revenue/tot.t_rev)
                - p.dist*rev.revenue/tot.t_rev - intr.amt*ar.ar/tar.t_ar,2) AS contribution
FROM rev JOIN ar ON ar.channel = rev.channel CROSS JOIN tot CROSS JOIN tar CROSS JOIN intr CROSS JOIN p;
-- Divide contribution by revenue for the margin, and by ar for contribution per R1 of receivables (about R0.79 vs R44.53).
-- The notebook and Excel model show the sensitivity to the distribution allocation (Subscription lead vanishes at about 1.5x delivery cost).

-- 4.2 EXISTING SUBSCRIPTION BASE: revenue per customer (tests the R120,000 per-account assumption). Expected about R180.7k
SELECT COUNT(DISTINCT customer_id) AS active_customers, ROUND(SUM(line_revenue),2) AS revenue,
       ROUND(SUM(line_revenue)/COUNT(DISTINCT customer_id),2) AS revenue_per_customer
FROM v_sales WHERE fy='FY2025' AND channel='Subscription';

-- 4.3 CUSTOMER BASE BY CHANNEL AND SEGMENT (who the new accounts would resemble)
SELECT channel, segment, COUNT(*) AS customers, ROUND(AVG(credit_limit),0) AS avg_credit_limit, MIN(payment_terms) AS terms
FROM sizwe_customers GROUP BY channel, segment ORDER BY channel, customers DESC;

-- 4.4 HISTORICAL ONBOARDING RATE: Subscription customers onboarded per month (feeds Growth Ceiling in the model)
SELECT EXTRACT(YEAR FROM onboarded_date) AS yr, EXTRACT(MONTH FROM onboarded_date) AS mth, COUNT(*) AS new_customers
FROM sizwe_customers WHERE channel='Subscription' GROUP BY 1, 2 ORDER BY 1, 2;
-- Expected: 2021-2023 averaged 86 a year = 7.17 a month (129 in 18 months). Put 7.17 in Assumptions!hist_rate. Caution: see 1.5.6b.

-- 4.5 CAPSULE PRODUCTION CAPACITY PROXY: monthly roasted kg, Capsules vs peak
SELECT EXTRACT(YEAR FROM rb.roast_date) AS yr, EXTRACT(MONTH FROM rb.roast_date) AS mth, ROUND(SUM(rb.roasted_kg_out),0) AS roasted_kg
FROM sizwe_roast_batches rb JOIN sizwe_products p ON p.sku = rb.sku WHERE p.product_line = 'Capsules'
GROUP BY 1, 2 ORDER BY 1, 2;
-- Compare the peak month with the average to see how much headroom exists (engineering must confirm the real ceiling).

-- 4.6 CHURN PROXY: Subscription customers with orders in FY2024 but none in FY2025 (feeds churn assumption)
SELECT COUNT(*) AS customers_active_fy24, SUM(CASE WHEN fy25 = 0 THEN 1 ELSE 0 END) AS lost_in_fy25
FROM (SELECT customer_id, SUM(CASE WHEN fy='FY2024' THEN 1 ELSE 0 END) AS fy24, SUM(CASE WHEN fy='FY2025' THEN 1 ELSE 0 END) AS fy25
      FROM v_sales WHERE channel='Subscription' GROUP BY customer_id) t WHERE fy24 > 0;
-- Expected: 800 active in FY24, 0 lost in FY25 (observed churn is zero; but the ledger also shows 0 new customers in FY25).
