-- =========================================================
-- 06_analytical_views.sql
-- Analytical views. Canceled and unavailable orders are
-- excluded from revenue.
-- =========================================================

-- 1. Monthly sales trend: month-over-month growth, 3-month moving average, running total
CREATE OR REPLACE VIEW dw.vw_monthly_sales AS
WITH monthly AS (
    SELECT
        d.year_month,
        COUNT(DISTINCT f.order_id)  AS orders,
        SUM(f.price)                AS revenue,
        SUM(f.freight_value)        AS freight
    FROM dw.fact_sales f
    JOIN dw.dim_date d ON d.date_key = f.purchase_date_key
    WHERE f.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY d.year_month
)
SELECT
    year_month,
    orders,
    revenue,
    freight,
    ROUND(revenue / orders, 2)                                   AS avg_order_value,
    LAG(revenue) OVER w                                          AS prev_month_revenue,
    ROUND(100.0 * (revenue - LAG(revenue) OVER w)
          / NULLIF(LAG(revenue) OVER w, 0), 1)                   AS mom_growth_pct,
    ROUND(AVG(revenue) OVER (w ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2)
                                                                 AS revenue_3m_avg,
    SUM(revenue) OVER (w ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
                                                                 AS cumulative_revenue
FROM monthly
WINDOW w AS (ORDER BY year_month);


-- 2. Category performance with ranking and ABC (Pareto) classification:
--    A = categories making up the first 80% of revenue, B = next 15%, C = the rest
CREATE OR REPLACE VIEW dw.vw_category_performance AS
WITH category_totals AS (
    SELECT
        p.category,
        COUNT(DISTINCT f.order_id)  AS orders,
        COUNT(*)                    AS items_sold,
        SUM(f.price)                AS revenue,
        ROUND(AVG(f.price), 2)      AS avg_item_price
    FROM dw.fact_sales f
    JOIN dw.dim_product p ON p.product_id = f.product_id
    WHERE f.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY p.category
),
ranked AS (
    SELECT
        *,
        RANK() OVER (ORDER BY revenue DESC)                       AS revenue_rank,
        ROUND(100.0 * revenue / SUM(revenue) OVER (), 2)          AS revenue_share_pct,
        ROUND(100.0 * SUM(revenue) OVER (ORDER BY revenue DESC
                      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
              / SUM(revenue) OVER (), 2)                          AS cumulative_share_pct
    FROM category_totals
)
SELECT
    *,
    CASE
        WHEN cumulative_share_pct <= 80 THEN 'A'
        WHEN cumulative_share_pct <= 95 THEN 'B'
        ELSE 'C'
    END AS abc_class
FROM ranked;


-- 3. Delivery performance by customer state (order level, delivered orders only)
CREATE OR REPLACE VIEW dw.vw_delivery_by_state AS
WITH order_level AS (
    -- fact_sales is item level, so reduce to one row per order first
    SELECT DISTINCT
        f.order_id,
        c.state,
        f.delivery_days,
        f.is_late
    FROM dw.fact_sales f
    JOIN dw.dim_customer c ON c.customer_id = f.customer_id
    WHERE f.order_status = 'delivered'
      AND f.delivered_ts IS NOT NULL
)
SELECT
    state,
    COUNT(*)                                                       AS delivered_orders,
    ROUND(AVG(delivery_days), 1)                                   AS avg_delivery_days,
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days))::NUMERIC, 1)
                                                                   AS median_delivery_days,
    ROUND(100.0 * AVG(CASE WHEN is_late THEN 1 ELSE 0 END), 1)     AS late_rate_pct,
    RANK() OVER (ORDER BY AVG(delivery_days) DESC)                 AS slowest_rank
FROM order_level
GROUP BY state;


-- Check: top 10 categories
SELECT category, revenue, revenue_rank, revenue_share_pct, cumulative_share_pct, abc_class
FROM dw.vw_category_performance
ORDER BY revenue_rank
LIMIT 10;
