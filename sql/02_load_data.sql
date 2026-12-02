-- =========================================================
-- 02_load_data.sql
-- Load raw CSV files into staging tables.
-- Download the dataset from Kaggle (see README) and change
-- the folder path below to where you extracted the files.
-- =========================================================
COPY stg.orders FROM 'C:/olist/olist_orders_dataset.csv'
    WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

COPY stg.order_items FROM 'C:/olist/olist_order_items_dataset.csv'
    WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

COPY stg.payments FROM 'C:/olist/olist_order_payments_dataset.csv'
    WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

COPY stg.customers FROM 'C:/olist/olist_customers_dataset.csv'
    WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

COPY stg.products FROM 'C:/olist/olist_products_dataset.csv'
    WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

COPY stg.sellers FROM 'C:/olist/olist_sellers_dataset.csv'
    WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

COPY stg.category_translation FROM 'C:/olist/product_category_name_translation.csv'
    WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- Check row counts
-- Expected: orders 99,441 | order_items 112,650 | payments 103,886 | customers 99,441
--           products 32,951 | sellers 3,095 | category_translation 71
SELECT 'orders' AS table_name, COUNT(*) AS row_count FROM stg.orders
UNION ALL SELECT 'order_items', COUNT(*) FROM stg.order_items
UNION ALL SELECT 'payments', COUNT(*) FROM stg.payments
UNION ALL SELECT 'customers', COUNT(*) FROM stg.customers
UNION ALL SELECT 'products', COUNT(*) FROM stg.products
UNION ALL SELECT 'sellers', COUNT(*) FROM stg.sellers
UNION ALL SELECT 'category_translation', COUNT(*) FROM stg.category_translation;
