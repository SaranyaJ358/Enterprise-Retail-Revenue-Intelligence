-- 1. VIEW: Customer RFM (Recency, Frequency, Monetary) Segmentation
CREATE OR REPLACE VIEW vw_rfm_segmentation AS
WITH max_dt AS (
    -- Use the dataset's latest order date as the reference "today" date
    SELECT MAX(order_date) AS ref_date FROM fact_orders WHERE order_status = 'delivered'
),
customer_metrics AS (
    SELECT 
        fo.customer_unique_id,
        dc.customer_city,
        dc.customer_state,
        (SELECT ref_date FROM max_dt) - MAX(fo.order_date) AS recency_days,
        COUNT(DISTINCT fo.order_id) AS frequency_orders,
        SUM(fo.total_payment_value)::NUMERIC(10,2) AS monetary_value,
        AVG(fo.avg_review_score)::NUMERIC(3,2) AS avg_rating
    FROM fact_orders fo
    JOIN dim_customers dc ON fo.customer_unique_id = dc.customer_unique_id
    WHERE fo.order_status = 'delivered'
    GROUP BY fo.customer_unique_id, dc.customer_city, dc.customer_state
),
rfm_scores AS (
    SELECT 
        *,
        -- Lower recency_days = better score (4 is most recent)
        NTILE(4) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(4) OVER (ORDER BY frequency_orders ASC) AS f_score,
        NTILE(4) OVER (ORDER BY monetary_value ASC) AS m_score
    FROM customer_metrics
)
SELECT 
    *,
    (r_score + f_score + m_score) AS total_rfm_score,
    CASE 
        WHEN r_score = 4 AND f_score >= 3 AND m_score >= 3 THEN 'Champions'
        WHEN r_score >= 3 AND m_score >= 3 THEN 'Loyal High-Spenders'
        WHEN r_score <= 2 AND m_score >= 3 THEN 'At-Risk High Value'
        WHEN r_score = 4 AND f_score <= 2 THEN 'Recent New Customers'
        ELSE 'Hibernating / Low Value'
    END AS customer_segment
FROM rfm_scores;


-- 2. VIEW: Monthly Cohort Retention Analysis
CREATE OR REPLACE VIEW vw_cohort_retention AS
WITH first_purchase AS (
    SELECT 
        customer_unique_id,
        DATE_TRUNC('month', MIN(order_date))::DATE AS cohort_month
    FROM fact_orders
    WHERE order_status = 'delivered'
    GROUP BY customer_unique_id
),
order_activities AS (
    SELECT 
        fo.customer_unique_id,
        fp.cohort_month,
        DATE_TRUNC('month', fo.order_date)::DATE AS activity_month,
        (EXTRACT(YEAR FROM fo.order_date) - EXTRACT(YEAR FROM fp.cohort_month)) * 12 +
        (EXTRACT(MONTH FROM fo.order_date) - EXTRACT(MONTH FROM fp.cohort_month)) AS month_index
    FROM fact_orders fo
    JOIN first_purchase fp ON fo.customer_unique_id = fp.customer_unique_id
    WHERE fo.order_status = 'delivered'
)
SELECT 
    cohort_month,
    month_index,
    COUNT(DISTINCT customer_unique_id) AS active_customers
FROM order_activities
GROUP BY cohort_month, month_index
ORDER BY cohort_month, month_index;


-- 3. VIEW: Seller SLA & Revenue Performance Scorecard
CREATE OR REPLACE VIEW vw_seller_sla_performance AS
WITH seller_stats AS (
    SELECT 
        ds.seller_id,
        ds.seller_city,
        ds.seller_state,
        COUNT(DISTINCT fi.order_id) AS total_orders,
        SUM(fi.price)::NUMERIC(12,2) AS total_product_revenue,
        AVG(fo.actual_delivery_days)::NUMERIC(5,1) AS avg_delivery_days,
        SUM(CASE WHEN fo.delivery_sla_status = 'Delayed' THEN 1 ELSE 0 END) AS delayed_orders,
        AVG(fo.avg_review_score)::NUMERIC(3,2) AS avg_seller_rating
    FROM fact_order_items fi
    JOIN fact_orders fo ON fi.order_id = fo.order_id
    JOIN dim_sellers ds ON fi.seller_id = ds.seller_id
    WHERE fo.order_status = 'delivered'
    GROUP BY ds.seller_id, ds.seller_city, ds.seller_state
    HAVING COUNT(DISTINCT fi.order_id) >= 10 -- Filter active sellers with at least 10 orders
)
SELECT 
    *,
    ROUND((delayed_orders::NUMERIC / total_orders) * 100, 2) AS delay_rate_pct,
    DENSE_RANK() OVER (ORDER BY total_product_revenue DESC) AS revenue_rank
FROM seller_stats;
