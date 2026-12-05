-- 1. Drop existing tables if re-running
DROP TABLE IF EXISTS fact_order_items CASCADE;
DROP TABLE IF EXISTS fact_orders CASCADE;
DROP TABLE IF EXISTS dim_customers CASCADE;
DROP TABLE IF EXISTS dim_products CASCADE;
DROP TABLE IF EXISTS dim_sellers CASCADE;

-- 2. Create Dimension: Customers (Deduplicated by unique customer ID)
CREATE TABLE dim_customers AS
SELECT DISTINCT ON (customer_unique_id)
    customer_unique_id,
    customer_city,
    customer_state,
    customer_zip_code_prefix
FROM raw_customers;

ALTER TABLE dim_customers ADD PRIMARY KEY (customer_unique_id);

-- 3. Create Dimension: Products (With English category names)
CREATE TABLE dim_products AS
SELECT 
    p.product_id,
    COALESCE(t.product_category_name_english, p.product_category_name, 'Unknown') AS category_name,
    p.product_weight_g,
    p.product_length_cm,
    p.product_height_cm,
    p.product_width_cm
FROM raw_products p
LEFT JOIN raw_category_translation t 
    ON p.product_category_name = t.product_category_name;

ALTER TABLE dim_products ADD PRIMARY KEY (product_id);

-- 4. Create Dimension: Sellers
CREATE TABLE dim_sellers AS
SELECT DISTINCT
    seller_id,
    seller_city,
    seller_state
FROM raw_sellers;

ALTER TABLE dim_sellers ADD PRIMARY KEY (seller_id);

-- 5. Create Fact Table 1: Orders (Order-level delivery, payment & review metrics)
CREATE TABLE fact_orders AS
WITH payment_agg AS (
    SELECT 
        order_id,
        SUM(payment_value) AS total_payment_value,
        MAX(payment_type) AS primary_payment_type,
        MAX(payment_installments) AS max_installments
    FROM raw_order_payments
    GROUP BY order_id
),
review_agg AS (
    SELECT 
        order_id,
        AVG(review_score)::NUMERIC(3,2) AS avg_review_score
    FROM raw_order_reviews
    GROUP BY order_id
)
SELECT 
    o.order_id,
    c.customer_unique_id,
    o.order_status,
    o.order_purchase_timestamp,
    DATE(o.order_purchase_timestamp) AS order_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    o.actual_delivery_days,
    o.estimated_vs_actual_diff,
    CASE 
        WHEN o.order_status = 'delivered' AND o.estimated_vs_actual_diff >= 0 THEN 'On-Time'
        WHEN o.order_status = 'delivered' AND o.estimated_vs_actual_diff < 0 THEN 'Delayed'
        ELSE 'Not Delivered'
    END AS delivery_sla_status,
    COALESCE(p.total_payment_value, 0) AS total_payment_value,
    COALESCE(p.primary_payment_type, 'Unknown') AS primary_payment_type,
    r.avg_review_score
FROM raw_orders o
JOIN raw_customers c ON o.customer_id = c.customer_id
LEFT JOIN payment_agg p ON o.order_id = p.order_id
LEFT JOIN review_agg r ON o.order_id = r.order_id;

ALTER TABLE fact_orders ADD PRIMARY KEY (order_id);
CREATE INDEX idx_fact_orders_customer ON fact_orders(customer_unique_id);
CREATE INDEX idx_fact_orders_date ON fact_orders(order_date);

-- 6. Create Fact Table 2: Order Items (Line-item product & seller revenue)
CREATE TABLE fact_order_items AS
SELECT 
    oi.order_id,
    oi.order_item_id,
    fo.customer_unique_id,
    oi.product_id,
    oi.seller_id,
    fo.order_date,
    fo.order_status,
    oi.price,
    oi.freight_value,
    (oi.price + oi.freight_value) AS total_item_value
FROM raw_order_items oi
JOIN fact_orders fo ON oi.order_id = fo.order_id;

CREATE INDEX idx_fact_items_product ON fact_order_items(product_id);
CREATE INDEX idx_fact_items_seller ON fact_order_items(seller_id);
