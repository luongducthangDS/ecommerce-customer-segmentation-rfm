-- ============================================================================
-- RFM Customer Segmentation using SQL window functions
-- Dataset: Olist Brazilian E-Commerce (data/olist_*.csv)
-- Dialect: DuckDB (portable to PostgreSQL with minor syntax changes:
--          read_csv_auto(...) -> actual table names; DATE_DIFF stays same in PG)
-- ============================================================================

WITH delivered_orders AS (
    -- customer_unique_id, not customer_id, identifies a real person in Olist
    -- (customer_id is a surrogate key generated per order)
    SELECT o.order_id, o.customer_id, o.order_purchase_timestamp, c.customer_unique_id
    FROM read_csv_auto('data/olist_orders_dataset.csv') o
    JOIN read_csv_auto('data/olist_customers_dataset.csv') c
        ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
),

order_value AS (
    -- sum across installments/vouchers per order
    SELECT order_id, SUM(payment_value) AS payment_value
    FROM read_csv_auto('data/olist_order_payments_dataset.csv')
    GROUP BY order_id
),

orders_enriched AS (
    SELECT d.customer_unique_id, d.order_id, d.order_purchase_timestamp,
           COALESCE(v.payment_value, 0) AS payment_value
    FROM delivered_orders d
    LEFT JOIN order_value v ON d.order_id = v.order_id
),

customer_rfm AS (
    SELECT
        customer_unique_id,
        DATE_DIFF(
            'day',
            MAX(order_purchase_timestamp),
            (SELECT MAX(order_purchase_timestamp) FROM orders_enriched) + INTERVAL 1 DAY
        ) AS recency,
        COUNT(DISTINCT order_id) AS frequency,
        SUM(payment_value) AS monetary
    FROM orders_enriched
    GROUP BY customer_unique_id
),

-- window functions: NTILE splits each metric into quintiles (1-5)
rfm_scored AS (
    SELECT
        *,
        NTILE(5) OVER (ORDER BY recency DESC)  AS r_score,   -- more recent purchase = higher score
        NTILE(5) OVER (ORDER BY frequency ASC) AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC)  AS m_score
    FROM customer_rfm
),

segmented AS (
    SELECT
        *,
        (r_score + f_score + m_score) AS rfm_score,
        CASE
            WHEN frequency > 1 AND r_score >= 4                THEN 'Loyal / Repeat'
            WHEN (r_score + f_score + m_score) >= 12           THEN 'Champions'
            WHEN r_score >= 4 AND frequency = 1                THEN 'New (single order, recent)'
            WHEN r_score <= 2 AND m_score >= 4                 THEN 'At Risk (high value, lapsed)'
            WHEN r_score <= 2                                  THEN 'Lost / Lapsed'
            ELSE 'Others'
        END AS segment
    FROM rfm_scored
)

-- final rollup: segment size + revenue concentration, using a window aggregate
-- (SUM(...) OVER ()) to compute % share without a second pass over the data
SELECT
    segment,
    COUNT(*)                                                    AS customers,
    ROUND(AVG(monetary), 2)                                     AS avg_monetary,
    ROUND(SUM(monetary), 2)                                     AS total_monetary,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)          AS pct_customers,
    ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 2) AS pct_revenue
FROM segmented
GROUP BY segment
ORDER BY total_monetary DESC;
