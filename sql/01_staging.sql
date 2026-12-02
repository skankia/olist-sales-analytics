-- =========================================================
-- 01_staging.sql
-- Schemas and raw staging tables
--   stg = raw data loaded as-is from CSV
--   dw  = cleaned dimensional model (star schema)
-- =========================================================
CREATE SCHEMA IF NOT EXISTS stg;
CREATE SCHEMA IF NOT EXISTS dw;

-- All staging columns are TEXT on purpose:
-- raw data is loaded as-is, and types are cast later in the transformation step
CREATE TABLE stg.orders (
    order_id TEXT, customer_id TEXT, order_status TEXT,
    order_purchase_timestamp TEXT, order_approved_at TEXT,
    order_delivered_carrier_date TEXT, order_delivered_customer_date TEXT,
    order_estimated_delivery_date TEXT
);

CREATE TABLE stg.order_items (
    order_id TEXT, order_item_id TEXT, product_id TEXT, seller_id TEXT,
    shipping_limit_date TEXT, price TEXT, freight_value TEXT
);

CREATE TABLE stg.payments (
    order_id TEXT, payment_sequential TEXT, payment_type TEXT,
    payment_installments TEXT, payment_value TEXT
);

CREATE TABLE stg.customers (
    customer_id TEXT, customer_unique_id TEXT, customer_zip_code_prefix TEXT,
    customer_city TEXT, customer_state TEXT
);

-- Column names keep the source typo ("lenght") to match the CSV header;
-- they are renamed in the transformation step
CREATE TABLE stg.products (
    product_id TEXT, product_category_name TEXT, product_name_lenght TEXT,
    product_description_lenght TEXT, product_photos_qty TEXT,
    product_weight_g TEXT, product_length_cm TEXT,
    product_height_cm TEXT, product_width_cm TEXT
);

CREATE TABLE stg.sellers (
    seller_id TEXT, seller_zip_code_prefix TEXT,
    seller_city TEXT, seller_state TEXT
);

CREATE TABLE stg.category_translation (
    product_category_name TEXT, product_category_name_english TEXT
);
