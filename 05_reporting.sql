-- 05_reporting.sql
-- Olist delivery, seller penalties, and customer review reports

SET PAGESIZE 100
SET LINESIZE 180

CREATE OR REPLACE VIEW v_seller_late_monthly AS
SELECT TRUNC(CAST(actual_delivery_date AS DATE), 'MM') AS delivery_month,
       seller_id,
       COUNT(*) AS late_deliveries,
       SUM(delay_days) AS total_delay_days
FROM delivery_sla_breaches
GROUP BY TRUNC(CAST(actual_delivery_date AS DATE), 'MM'), seller_id;

CREATE OR REPLACE VIEW v_market_delivery_monthly AS
WITH classified AS (
    SELECT TRUNC(CAST(order_delivered_customer_date AS DATE), 'MM')
               AS delivery_month,
           CASE
               WHEN order_delivered_customer_date > order_estimated_delivery_date
               THEN 1 ELSE 0
           END AS is_late
    FROM orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
      AND order_estimated_delivery_date IS NOT NULL
)
SELECT delivery_month,
       COUNT(*) AS delivered_orders,
       COUNT(*) - SUM(is_late) AS on_time_orders,
       SUM(is_late) AS late_orders,
       ROUND(100 * (COUNT(*) - SUM(is_late)) / COUNT(*), 2) AS on_time_pct,
       ROUND(100 * SUM(is_late) / COUNT(*), 2) AS late_pct
FROM classified
GROUP BY delivery_month;

CREATE OR REPLACE VIEW v_seller_penalty_totals AS
SELECT seller_id,
       COUNT(*) AS penalty_records,
       SUM(penalty_amount) AS total_brl
FROM seller_penalties
GROUP BY seller_id;

CREATE OR REPLACE VIEW v_category_delivery_delays AS
WITH order_categories AS (
    SELECT DISTINCT oi.order_id, p.product_category_name
    FROM order_items oi
    JOIN products p ON p.product_id = oi.product_id
    WHERE p.product_category_name IS NOT NULL
)
SELECT oc.product_category_name,
       COUNT(*) AS late_orders,
       ROUND(AVG(pkg_delivery_rules.delay_days(
           o.order_delivered_customer_date,
           o.order_estimated_delivery_date
       )), 2) AS avg_delay_days
FROM order_categories oc
JOIN orders o ON o.order_id = oc.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date > o.order_estimated_delivery_date
GROUP BY oc.product_category_name;

CREATE OR REPLACE VIEW v_region_review_delays AS
WITH order_scores AS (
    SELECT order_id, AVG(review_score) AS avg_order_score
    FROM order_reviews
    WHERE review_score IS NOT NULL
    GROUP BY order_id
),
reviewed_deliveries AS (
    SELECT c.customer_state AS shipping_state,
           pkg_delivery_rules.delay_days(
               o.order_delivered_customer_date,
               o.order_estimated_delivery_date
           ) AS delay_days,
           r.avg_order_score
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    JOIN order_scores r ON r.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
      AND o.order_estimated_delivery_date IS NOT NULL
)
SELECT shipping_state,
       CASE
           WHEN delay_days = 0 THEN 'On time'
           WHEN delay_days <= 3 THEN '1-3 days late'
           WHEN delay_days <= 7 THEN '4-7 days late'
           ELSE '8+ days late'
       END AS delay_group,
       COUNT(*) AS reviewed_orders,
       ROUND(AVG(avg_order_score), 2) AS mean_review_score
FROM reviewed_deliveries
GROUP BY shipping_state,
         CASE
             WHEN delay_days = 0 THEN 'On time'
             WHEN delay_days <= 3 THEN '1-3 days late'
             WHEN delay_days <= 7 THEN '4-7 days late'
             ELSE '8+ days late'
         END;

PROMPT === 5.1 Top three sellers by late deliveries each month ===

SELECT delivery_month, seller_rank, seller_id, late_deliveries, total_delay_days
FROM (
    SELECT v.*,
           ROW_NUMBER() OVER (
               PARTITION BY delivery_month
               ORDER BY late_deliveries DESC, total_delay_days DESC, seller_id
           ) AS seller_rank
    FROM v_seller_late_monthly v
)
WHERE seller_rank <= 3
ORDER BY delivery_month, seller_rank;

PROMPT === 5.2 Monthly marketplace delivery rates ===

SELECT delivery_month, delivered_orders, on_time_orders,
       late_orders, on_time_pct, late_pct
FROM v_market_delivery_monthly
ORDER BY delivery_month;

PROMPT === 5.3 Reconcile report totals ===

WITH market_totals AS (
    SELECT SUM(delivered_orders) AS delivered_orders,
           SUM(on_time_orders) AS on_time_orders,
           SUM(late_orders) AS late_orders
    FROM v_market_delivery_monthly
),
seller_totals AS (
    SELECT SUM(late_deliveries) AS seller_breaches
    FROM v_seller_late_monthly
)
SELECT m.delivered_orders,
       m.on_time_orders,
       m.late_orders,
       s.seller_breaches
FROM market_totals m
CROSS JOIN seller_totals s;

PROMPT === 5.4 Penalty amounts by tier ===

SELECT penalty_tier,
       COUNT(*) AS record_count,
       SUM(penalty_amount) AS total_brl
FROM seller_penalties
GROUP BY penalty_tier
ORDER BY penalty_tier;

PROMPT === 5.5 Active sellers awaiting review ===

SELECT f.seller_id,
       f.total_orders,
       f.on_time_orders,
       f.on_time_rate AS on_time_pct,
       f.flagged_at
FROM seller_review_flags f
JOIN sellers s ON s.seller_id = f.seller_id
WHERE f.flag_status = 'OPEN'
  AND s.account_status = 'ACTIVE'
ORDER BY f.on_time_rate, f.total_orders DESC, f.seller_id;

PROMPT === 5.6 Top 10 sellers by total penalties ===

SELECT seller_id, penalty_records, total_brl
FROM v_seller_penalty_totals
ORDER BY total_brl DESC, seller_id
FETCH FIRST 10 ROWS ONLY;

PROMPT === 5.7 Longest average delays by product category ===

SELECT product_category_name, late_orders, avg_delay_days
FROM v_category_delivery_delays
ORDER BY avg_delay_days DESC, late_orders DESC, product_category_name
FETCH FIRST 10 ROWS ONLY;

PROMPT === 5.8 Review scores by shipping state and delay ===

SELECT shipping_state, delay_group, reviewed_orders, mean_review_score
FROM v_region_review_delays
ORDER BY shipping_state,
         CASE delay_group
             WHEN 'On time' THEN 0
             WHEN '1-3 days late' THEN 1
             WHEN '4-7 days late' THEN 2
             ELSE 3
         END;

PROMPT === Oracle object status ===

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'V_SELLER_LATE_MONTHLY',
    'V_MARKET_DELIVERY_MONTHLY',
    'V_SELLER_PENALTY_TOTALS',
    'V_CATEGORY_DELIVERY_DELAYS',
    'V_REGION_REVIEW_DELAYS'
)
ORDER BY object_name;

SELECT name, type, line, position, text
FROM user_errors
WHERE name IN (
    'V_SELLER_LATE_MONTHLY',
    'V_MARKET_DELIVERY_MONTHLY',
    'V_SELLER_PENALTY_TOTALS',
    'V_CATEGORY_DELIVERY_DELAYS',
    'V_REGION_REVIEW_DELAYS'
)
  AND attribute = 'ERROR'
ORDER BY name, type, sequence;