-- =========================================================
-- 03_dimensions.sql
-- Dimension tables. Scripts are re-runnable:
-- each table is dropped and rebuilt.
-- =========================================================

-- Customers: trim text, standardize city (Title Case) and state (UPPER)
DROP TABLE IF EXISTS dw.dim_customer CASCADE;
CREATE TABLE dw.dim_customer AS
SELECT
    customer_id,
    customer_unique_id,                       -- real customer (customer_id is per order)
    customer_zip_code_prefix      AS zip_code_prefix,
    INITCAP(TRIM(customer_city))  AS city,
    UPPER(TRIM(customer_state))   AS state
FROM stg.customers;

ALTER TABLE dw.dim_customer ADD PRIMARY KEY (customer_id);


-- Products: cast numeric columns, fix source typos in column names,
-- translate categories to English (fallback to Portuguese name, then 'Unknown')
DROP TABLE IF EXISTS dw.dim_product CASCADE;
CREATE TABLE dw.dim_product AS
SELECT
    p.product_id,
    INITCAP(REPLACE(
        COALESCE(t.product_category_name_english, p.product_category_name, 'unknown'),
        '_', ' '))                            AS category,
    p.product_name_lenght::INT                AS name_length,
    p.product_description_lenght::INT         AS description_length,
    p.product_photos_qty::INT                 AS photos_qty,
    p.product_weight_g::INT                   AS weight_g,
    p.product_length_cm::INT                  AS length_cm,
    p.product_height_cm::INT                  AS height_cm,
    p.product_width_cm::INT                   AS width_cm
FROM stg.products p
LEFT JOIN stg.category_translation t
       ON t.product_category_name = p.product_category_name;

ALTER TABLE dw.dim_product ADD PRIMARY KEY (product_id);


-- Sellers: same cleaning rules as customers
DROP TABLE IF EXISTS dw.dim_seller CASCADE;
CREATE TABLE dw.dim_seller AS
SELECT
    seller_id,
    seller_zip_code_prefix        AS zip_code_prefix,
    INITCAP(TRIM(seller_city))    AS city,
    UPPER(TRIM(seller_state))     AS state
FROM stg.sellers;

ALTER TABLE dw.dim_seller ADD PRIMARY KEY (seller_id);


-- Date dimension: one row per day, covering every date that appears in orders
DROP TABLE IF EXISTS dw.dim_date CASCADE;
CREATE TABLE dw.dim_date AS
SELECT
    TO_CHAR(d, 'YYYYMMDD')::INT           AS date_key,
    d::DATE                               AS full_date,
    EXTRACT(YEAR    FROM d)::INT          AS year,
    EXTRACT(QUARTER FROM d)::INT          AS quarter,
    EXTRACT(MONTH   FROM d)::INT          AS month,
    TO_CHAR(d, 'Mon')                     AS month_name,
    TO_CHAR(d, 'YYYY-MM')                 AS year_month,
    EXTRACT(ISODOW  FROM d)::INT          AS day_of_week,   -- 1 = Monday, 7 = Sunday
    TO_CHAR(d, 'Dy')                      AS day_name,
    EXTRACT(ISODOW  FROM d) IN (6, 7)     AS is_weekend
FROM generate_series(
        (SELECT MIN(order_purchase_timestamp::TIMESTAMP)::DATE FROM stg.orders),
        (SELECT MAX(GREATEST(order_purchase_timestamp::TIMESTAMP,
                             order_delivered_customer_date::TIMESTAMP,
                             order_estimated_delivery_date::TIMESTAMP))::DATE
         FROM stg.orders),
        INTERVAL '1 day'
     ) AS d;

ALTER TABLE dw.dim_date ADD PRIMARY KEY (date_key);


-- Check row counts
SELECT 'dim_customer' AS table_name, COUNT(*) AS row_count FROM dw.dim_customer
UNION ALL SELECT 'dim_product', COUNT(*) FROM dw.dim_product
UNION ALL SELECT 'dim_seller',  COUNT(*) FROM dw.dim_seller
UNION ALL SELECT 'dim_date',    COUNT(*) FROM dw.dim_date;
