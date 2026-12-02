# Olist E-Commerce Sales Analytics: SQL + Power BI

End-to-end analytics project on ~100,000 real orders from **Olist**, a Brazilian e-commerce marketplace (2016–2018).
Raw CSV files are loaded into **PostgreSQL**, transformed with SQL into a **star schema**, validated with
**automated data quality checks**, and visualized in a **Power BI** report.

![Sales Overview](images/01_sales_overview.png)

## What this project shows

- **ETL in SQL:** raw staging layer, type casting, cleaning, standardization and category translation
- **Data modeling:** star schema with one fact table and four dimensions, primary and foreign keys
- **Data quality and reconciliation:** 12 automated checks comparing the model against the source (row counts, amount totals, NULL keys, invalid dates)
- **Advanced SQL:** CTEs, window functions (`LAG`, `RANK`, running totals, moving averages), `DISTINCT ON`, `PERCENTILE_CONT`, Pareto (ABC) analysis
- **Power BI:** data model, DAX measures (time intelligence, order-level averages), 3-page interactive report

## Architecture

```mermaid
flowchart LR
    A[Olist CSV files<br/>7 files] -->|COPY| B[stg schema<br/>raw TEXT tables]
    B -->|SQL transform| C[dw schema<br/>star schema]
    C --> D[Data quality checks<br/>dw.dq_results]
    C --> E[Analytical views]
    C --> F[Power BI report]
    D --> F
```

### Data model (star schema)

| Table | Grain / content | Rows |
|---|---|---|
| `dw.fact_sales` | one row per order item: price, freight, allocated payment, delivery days, late flag | 112,650 |
| `dw.dim_customer` | customer, city, state | 99,441 |
| `dw.dim_product` | product, category (translated to English), dimensions | 32,951 |
| `dw.dim_seller` | seller, city, state | 3,095 |
| `dw.dim_date` | one row per calendar day | 800 |

**Design decision: payment allocation.** Payments in the source are stored per order, while the fact table is per item.
To avoid double-counting, each order's payment is allocated to its items in proportion to item value with a window function
(`SUM(...) OVER (PARTITION BY order_id)`).

## Data quality results

| # | Category | Check | Expected | Actual | Status |
|---|---|---|---|---|---|
| 1 | Completeness | Row count: stg.order_items vs fact_sales | 112,650 | 112,650 | PASS |
| 2 | Completeness | Row count: stg.customers vs dim_customer | 99,441 | 99,441 | PASS |
| 3 | Completeness | Row count: stg.products vs dim_product | 32,951 | 32,951 | PASS |
| 4 | Completeness | Row count: stg.sellers vs dim_seller | 3,095 | 3,095 | PASS |
| 5 | Reconciliation | Sum of price: source vs fact | 13,591,643.70 | 13,591,643.70 | PASS |
| 6 | Reconciliation | Sum of freight: source vs fact | 2,251,909.54 | 2,251,909.54 | PASS |
| 7 | Reconciliation | Sum of payments: source vs allocated | 15,846,280.17 | 15,846,281.23 | PASS (rounding) |
| 8 | Reconciliation | Orders where payment differs from item value | 0 | 295 | WARN |
| 9 | Reconciliation | Orders with items but no payment | 0 | 1 | WARN |
| 10 | Integrity | NULL keys in fact_sales | 0 | 0 | PASS |
| 11 | Validity | Delivered orders without delivery date | 0 | 8 | WARN |
| 12 | Validity | Delivery before purchase | 0 | 0 | PASS |

**9 PASS, 3 WARN, 0 FAIL.** All rows and amounts reconcile with the source. The 3 warnings are gaps in the source data,
not ETL errors, and are flagged so they can be reviewed instead of silently passing into reports.

![Data Quality](images/03_data_quality.png)

## Key findings

**Sales**
- Total revenue **R$ 13.49M** from **98,199 orders** and **94,983 unique customers**; average order value **R$ 137.42**
- Revenue grew steadily through 2017, jumped to about **R$ 1M in November 2017** (Black Friday), and stayed between R$ 0.75M and R$ 1M per month in 2018
- Top categories by revenue: **Health & Beauty, Watches & Gifts, Bed Bath & Table, Sports & Leisure, Computers & Accessories**
- Freight adds **16.6%** on top of product revenue

**Delivery**
- Average delivery time is **12.6 days**; **6.8%** of orders arrive after the promised date
- São Paulo (SP), the largest market, is the fastest at **8.8 days** on average
- Northern states (RR, AP, AM) take **26–29 days**, yet AP and AM have late rates below 3%, because longer delivery estimates are promised up front
- The real service problem is in **AL (21.4% late)** and **MA (17.4% late)**, where promised dates are missed most often

![Delivery Performance](images/02_delivery_performance.png)

> Note: September–December 2016 contains very few orders, and the data ends in September 2018,
> so the first and last months of the trend charts are not representative.

## Repository structure

```
sql/
  01_staging.sql            schemas and raw staging tables
  02_load_data.sql          COPY of the CSV files + row count check
  03_dimensions.sql         dim_customer, dim_product, dim_seller, dim_date
  04_fact_sales.sql         fact_sales with keys, payment allocation, delivery metrics
  05_data_quality.sql       12 automated checks stored in dw.dq_results
  06_analytical_views.sql   monthly trend, category Pareto, delivery by state
powerbi/
  measures.dax              DAX measures used in the report
images/                     report screenshots
```

## How to run

1. Install **PostgreSQL** and **Power BI Desktop**
2. Download the dataset from Kaggle: [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) and extract it (e.g. to `C:/olist`)
3. Create a database and run the scripts in `sql/` in order (`01` → `06`); adjust the file path in `02_load_data.sql`
4. In Power BI: **Get data → PostgreSQL database**, load the `dw` tables and views, relate `fact_sales` to the four dimensions, and add the measures from `powerbi/measures.dax`

## Tools

PostgreSQL · SQL (CTEs, window functions) · Power BI · DAX

## Data source

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), published by Olist on Kaggle.
The raw data is not included in this repository.
