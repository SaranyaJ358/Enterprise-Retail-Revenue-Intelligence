# End-to-End Retail Revenue & Customer Retention Intelligence Platform

## Business Problem
Multi-channel e-commerce platforms often struggle with disconnected sales data, unmonitored seller delivery delays, and high customer churn. This project builds an automated end-to-end analytics pipeline—ingesting 100,000+ raw order records via Python, modeling an enterprise Star Schema in PostgreSQL, and delivering a 3-page interactive Power BI executive suite.

## Architecture & Tech Stack
`Raw CSVs (Olist Dataset)` ➔ `Python (Pandas & SQLAlchemy ETL)` ➔ `PostgreSQL (Star Schema & Analytical Views)` ➔ `Power BI (DAX & Interactive Reporting)`

* **Python (`01_etl_pipeline.ipynb`):** Automated ingestion, deduplication, datetime standardization, and delivery SLA feature engineering across 8 relational tables.
* **PostgreSQL (`01_star_schema.sql`, `02_advanced_analytics.sql`):** Dimensional data modeling (`fact_orders`, `fact_order_items`, `dim_customers`, `dim_products`, `dim_sellers`) with primary/foreign keys, indexes, and analytical views using CTEs and Window Functions (`NTILE`, `DENSE_RANK`, `LAG`).
* **Power BI (`e_commerce.pbix`):** Custom `_Measures` folder with time-intelligence DAX (`MoM Revenue Growth %`, `On-Time Delivery %`, `At-Risk Revenue`), Decomposition Trees, and RFM segmentation.

---

## Executive Dashboard Preview

### 1. Executive Revenue & Growth Command Center
![Executive Revenue](01_executive_revenue.png)

### 2. Supply Chain & Seller SLA Tracker
![Supply Chain SLA](02_supply_chain_sla.png)

### 3. Customer Retention & RFM Action Plan
![Customer RFM](03_customer_rfm.png)

---

## Key Business Insights & Recommendations
1. **Delivery SLA Impact on Retention:** Orders delivered after the estimated SLA window experience significantly lower customer review scores. **Action:** Flag sellers exceeding a 10% delay rate for operational review.
2. **Revenue Concentration:** Top categories (`watches_gifts`, `health_beauty`, `computers_accessories`) drive a disproportionate share of total GMV, with credit cards accounting for over 70% of payment volume.
3. **Churn Recovery Opportunity:** RFM segmentation isolates high-spending **At-Risk High Value** customers who have not purchased recently. **Action:** Target this prioritized segment with personalized win-back discount campaigns.
