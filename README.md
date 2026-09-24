# E-commerce Customer Segmentation & Retention

**Dataset:** [Olist Brazilian E-Commerce](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) — 96,478 delivered orders, 93,358 unique customers, Sep 2016–Aug 2018.

## Key findings

- **Repeat purchase rate is only 3.0%.** 97 out of 100 customers never buy again. This is an acquisition-funded marketplace, not a retention-funded one — CAC efficiency matters far more here than loyalty programs.
- **Month-1 retention averages 5.45%** across acquisition cohorts, with no meaningful improvement over the 2-year window — churn is structural, not a seasonal blip.
- **Revenue is concentrated in two segments that together are only 30% of customers but 54% of revenue:** *Champions* (15.3% of customers, 27.2% of revenue) and *At Risk — high value, lapsed* (14.6% of customers, 26.6% of revenue). The "At Risk" segment alone represents ~R$4.1M in historical revenue that has gone cold.
- **So what:** the single highest-leverage action isn't loyalty perks for existing repeat buyers (there are barely any) — it's a win-back campaign targeted at the ~13,600 "At Risk, high value" customers, since they've already proven willingness to spend R$300+ per order.

## Data quality note (important gotcha)

Olist's `customer_id` is a surrogate key generated **per order**, not per person — using it directly for RFM makes every customer look like a one-time buyer. The real customer identity is `customer_unique_id` in `olist_customers_dataset.csv`. This analysis joins on that field; a portfolio piece that skips this join silently produces a meaningless 0% repeat rate.

## Method

1. Filter to `order_status == 'delivered'` (excludes cancelled/failed transactions).
2. Order value = sum of `payment_value` per order (captures installments/vouchers correctly).
3. RFM: Recency/Frequency/Monetary computed per `customer_unique_id`, scored into quintiles, mapped to 6 business-readable segments (see `segment()` in `analysis.py`).
4. Cohort retention: customers grouped by first-purchase month, tracked forward by months-since-acquisition.

## Files

- `dashboard.html` — **interactive dashboard, open directly in any browser** (no server needed)
- `outputs/report.pdf` — **3-page PDF report**, stakeholder-ready summary of findings
- `analysis.py` — full pipeline, reproducible end-to-end (`python analysis.py`)
- `sql/rfm_analysis.sql` — equivalent RFM segmentation implemented in SQL (CTEs + window functions: `NTILE`, `SUM() OVER()`), DuckDB dialect, portable to PostgreSQL
- `outputs/customer_rfm.csv` — RFM table, 1 row per customer
- `outputs/segment_summary.csv` — segment-level rollup (size, avg/total revenue)
- `outputs/cohort_retention_matrix.csv` — retention % by cohort × months-since-acquisition
- `outputs/segment_distribution.png`, `outputs/cohort_retention_heatmap.png` — charts
- `outputs/headline_stats.json` — top-line numbers

## Recommendation

1. Build a win-back flow (email/push + targeted discount) for the "At Risk, high value" segment — clear ROI given proven spend history.
2. Investigate why month-1 retention doesn't recover post-purchase — likely delivery experience / marketplace-seller trust rather than product fit, given Olist's multi-seller model. Would need `olist_order_reviews_dataset.csv` (review scores) as a follow-up cut.
3. Treat "New (single order, recent)" (27% of customers) as the real growth lever: a small lift in their conversion-to-second-order rate has outsized impact given how few customers currently reach that stage.
