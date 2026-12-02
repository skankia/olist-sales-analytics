-- =========================================================
-- 05_data_quality.sql
-- Data quality checks. Results are stored in dw.dq_results
-- with a status per check:
--   PASS = OK, WARN = source data issue to review, FAIL = ETL error
-- =========================================================
CREATE TABLE IF NOT EXISTS dw.dq_results (
    check_id        SERIAL PRIMARY KEY,
    run_ts          TIMESTAMP NOT NULL DEFAULT now(),
    check_category  TEXT,
    check_name      TEXT,
    expected_value  NUMERIC,
    actual_value    NUMERIC,
    difference      NUMERIC GENERATED ALWAYS AS (actual_value - expected_value) STORED,
    status          TEXT,
    details         TEXT
);

-- One transaction = one run: now() returns the same timestamp for every check
BEGIN;

-- ---------- COMPLETENESS ----------
-- 1. Every source order item is loaded into the fact table
INSERT INTO dw.dq_results (check_category, check_name, expected_value, actual_value, status, details)
SELECT 'Completeness', 'Row count: stg.order_items vs fact_sales', e, a,
       CASE WHEN a = e THEN 'PASS' ELSE 'FAIL' END,
       'Every source order item must exist in the fact table'
FROM (SELECT (SELECT COUNT(*) FROM stg.order_items) AS e,
             (SELECT COUNT(*) FROM dw.fact_sales)   AS a) x;

-- 2-4. Every source record is loaded into its dimension
INSERT INTO dw.dq_results (check_category, check_name, expected_value, actual_value, status, details)
SELECT 'Completeness', check_name, e, a,
       CASE WHEN a = e THEN 'PASS' ELSE 'FAIL' END,
       'Every source record must exist in the dimension'
FROM (
    SELECT 'Row count: stg.customers vs dim_customer' AS check_name,
           (SELECT COUNT(*) FROM stg.customers) AS e, (SELECT COUNT(*) FROM dw.dim_customer) AS a
    UNION ALL
    SELECT 'Row count: stg.products vs dim_product',
           (SELECT COUNT(*) FROM stg.products),  (SELECT COUNT(*) FROM dw.dim_product)
    UNION ALL
    SELECT 'Row count: stg.sellers vs dim_seller',
           (SELECT COUNT(*) FROM stg.sellers),   (SELECT COUNT(*) FROM dw.dim_seller)
) x;

-- ---------- RECONCILIATION ----------
-- 5. Total price matches the source exactly
INSERT INTO dw.dq_results (check_category, check_name, expected_value, actual_value, status, details)
SELECT 'Reconciliation', 'Sum of price: source vs fact', e, a,
       CASE WHEN a = e THEN 'PASS' ELSE 'FAIL' END,
       'Item prices must not change during transformation'
FROM (SELECT (SELECT SUM(price::NUMERIC(12,2)) FROM stg.order_items) AS e,
             (SELECT SUM(price) FROM dw.fact_sales)                   AS a) x;

-- 6. Total freight matches the source exactly
INSERT INTO dw.dq_results (check_category, check_name, expected_value, actual_value, status, details)
SELECT 'Reconciliation', 'Sum of freight: source vs fact', e, a,
       CASE WHEN a = e THEN 'PASS' ELSE 'FAIL' END,
       'Freight values must not change during transformation'
FROM (SELECT (SELECT SUM(freight_value::NUMERIC(12,2)) FROM stg.order_items) AS e,
             (SELECT SUM(freight_value) FROM dw.fact_sales)                   AS a) x;

-- 7. Allocated payments add up to source payments (small rounding tolerance)
INSERT INTO dw.dq_results (check_category, check_name, expected_value, actual_value, status, details)
SELECT 'Reconciliation', 'Sum of payments: source vs allocated', e, a,
       CASE WHEN ABS(a - e) <= 5 THEN 'PASS' ELSE 'FAIL' END,
       'Payment allocation must preserve the total (tolerance: 5.00 for rounding)'
FROM (SELECT (SELECT SUM(payment_value::NUMERIC(12,2)) FROM stg.payments
              WHERE order_id IN (SELECT order_id FROM dw.fact_sales)) AS e,
             (SELECT SUM(allocated_payment) FROM dw.fact_sales)       AS a) x;

-- 8. Orders where amount paid differs from item value
INSERT INTO dw.dq_results (check_category, check_name, expected_value, actual_value, status, details)
SELECT 'Reconciliation', 'Orders where payment differs from item value', 0, a,
       CASE WHEN a = 0 THEN 'PASS' ELSE 'WARN' END,
       'Usually caused by installment interest or vouchers in the source system'
FROM (SELECT COUNT(*) AS a
      FROM (SELECT order_id,
                   SUM(item_total)        AS item_value,
                   SUM(allocated_payment) AS paid
            FROM dw.fact_sales
            GROUP BY order_id) o
      WHERE ABS(paid - item_value) > 0.01) x;

-- 9. Orders that have items but no payment record
INSERT INTO dw.dq_results (check_category, check_name, expected_value, actual_value, status, details)
SELECT 'Reconciliation', 'Orders with items but no payment', 0, a,
       CASE WHEN a = 0 THEN 'PASS' ELSE 'WARN' END,
       'Source data gap: order exists without a payment record'
FROM (SELECT COUNT(DISTINCT order_id) AS a
      FROM dw.fact_sales WHERE allocated_payment IS NULL) x;

-- ---------- INTEGRITY ----------
-- 10. No NULL foreign keys in the fact table
INSERT INTO dw.dq_results (check_category, check_name, expected_value, actual_value, status, details)
SELECT 'Integrity', 'NULL keys in fact_sales', 0, a,
       CASE WHEN a = 0 THEN 'PASS' ELSE 'FAIL' END,
       'product_id, seller_id, customer_id and purchase_date_key must not be NULL'
FROM (SELECT COUNT(*) AS a FROM dw.fact_sales
      WHERE product_id IS NULL OR seller_id IS NULL
         OR customer_id IS NULL OR purchase_date_key IS NULL) x;

-- ---------- VALIDITY ----------
-- 11. Delivered orders without a delivery date
INSERT INTO dw.dq_results (check_category, check_name, expected_value, actual_value, status, details)
SELECT 'Validity', 'Delivered orders without delivery date', 0, a,
       CASE WHEN a = 0 THEN 'PASS' ELSE 'WARN' END,
       'Status is delivered but delivered timestamp is missing in the source'
FROM (SELECT COUNT(DISTINCT order_id) AS a FROM dw.fact_sales
      WHERE order_status = 'delivered' AND delivered_ts IS NULL) x;

-- 12. Delivery date earlier than purchase date
INSERT INTO dw.dq_results (check_category, check_name, expected_value, actual_value, status, details)
SELECT 'Validity', 'Delivery before purchase', 0, a,
       CASE WHEN a = 0 THEN 'PASS' ELSE 'FAIL' END,
       'A delivery cannot happen before the order is placed'
FROM (SELECT COUNT(DISTINCT order_id) AS a FROM dw.fact_sales
      WHERE delivered_ts < purchase_ts) x;

COMMIT;


-- Show results of the latest run
SELECT check_id, check_category, check_name,
       expected_value, actual_value, difference, status
FROM dw.dq_results
WHERE run_ts = (SELECT MAX(run_ts) FROM dw.dq_results)
ORDER BY check_id;
