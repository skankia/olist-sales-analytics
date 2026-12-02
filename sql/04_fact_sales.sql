-- =========================================================
-- 04_fact_sales.sql
-- Fact table: dw.fact_sales
-- Grain: one row per order item
-- =========================================================
DROP TABLE IF EXISTS dw.fact_sales CASCADE;

CREATE TABLE dw.fact_sales AS
WITH orders_clean AS (
    -- Cast order timestamps from TEXT
    SELECT
        order_id,
        customer_id,
        order_status,
        order_purchase_timestamp::TIMESTAMP       AS purchase_ts,
        order_approved_at::TIMESTAMP              AS approved_ts,
        order_delivered_carrier_date::TIMESTAMP   AS carrier_ts,
        order_delivered_customer_date::TIMESTAMP  AS delivered_ts,
        order_estimated_delivery_date::TIMESTAMP  AS estimated_ts
    FROM stg.orders
),
order_payments AS (
    -- Payments are stored per order (an order can have several payments)
    SELECT
        order_id,
        SUM(payment_value::NUMERIC(12,2))  AS order_payment_value,
        MAX(payment_installments::INT)     AS installments
    FROM stg.payments
    GROUP BY order_id
),
primary_payment AS (
    -- Main payment type = the payment with the highest value in the order
    SELECT DISTINCT ON (order_id)
        order_id,
        payment_type AS primary_payment_type
    FROM stg.payments
    ORDER BY order_id, payment_value::NUMERIC DESC, payment_sequential::INT
),
items AS (
    SELECT
        order_id,
        order_item_id::INT            AS order_item_id,
        product_id,
        seller_id,
        price::NUMERIC(12,2)          AS price,
        freight_value::NUMERIC(12,2)  AS freight_value
    FROM stg.order_items
)
SELECT
    i.order_id,
    i.order_item_id,
    i.product_id,
    i.seller_id,
    o.customer_id,
    TO_CHAR(o.purchase_ts, 'YYYYMMDD')::INT   AS purchase_date_key,
    o.order_status,
    o.purchase_ts,
    o.approved_ts,
    o.carrier_ts,
    o.delivered_ts,
    o.estimated_ts,
    i.price,
    i.freight_value,
    i.price + i.freight_value                 AS item_total,

    -- Allocate the order-level payment to items in proportion to item value,
    -- so payments are not double-counted at item level
    ROUND(
        op.order_payment_value * (i.price + i.freight_value)
        / NULLIF(SUM(i.price + i.freight_value) OVER (PARTITION BY i.order_id), 0)
    , 2)                                      AS allocated_payment,

    pp.primary_payment_type,
    op.installments,

    -- Days from purchase to delivery (NULL if not delivered)
    ROUND((EXTRACT(EPOCH FROM (o.delivered_ts - o.purchase_ts)) / 86400.0)::NUMERIC, 1)
                                              AS delivery_days,

    -- Late = delivered after the estimated delivery date
    CASE
        WHEN o.delivered_ts IS NULL THEN NULL
        WHEN o.delivered_ts::DATE > o.estimated_ts::DATE THEN TRUE
        ELSE FALSE
    END                                       AS is_late
FROM items i
JOIN orders_clean           o  ON o.order_id  = i.order_id
LEFT JOIN order_payments    op ON op.order_id = i.order_id
LEFT JOIN primary_payment   pp ON pp.order_id = i.order_id;


-- Keys: primary key on the grain, foreign keys to every dimension
ALTER TABLE dw.fact_sales ADD PRIMARY KEY (order_id, order_item_id);
ALTER TABLE dw.fact_sales ADD FOREIGN KEY (product_id)        REFERENCES dw.dim_product (product_id);
ALTER TABLE dw.fact_sales ADD FOREIGN KEY (seller_id)         REFERENCES dw.dim_seller (seller_id);
ALTER TABLE dw.fact_sales ADD FOREIGN KEY (customer_id)       REFERENCES dw.dim_customer (customer_id);
ALTER TABLE dw.fact_sales ADD FOREIGN KEY (purchase_date_key) REFERENCES dw.dim_date (date_key);


-- Quick check
SELECT
    COUNT(*)                   AS row_count,
    COUNT(DISTINCT order_id)   AS order_count,
    SUM(item_total)            AS total_item_value,
    SUM(allocated_payment)     AS total_allocated_payment
FROM dw.fact_sales;
