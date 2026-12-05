-- =====================================================================
-- Retail Sales and Inventory Control System
-- Script 05: insight views (dashboard data) and prediction views
-- Run as RETAIL_APP in XEPDB1 , after scripts 01-04.
--
-- The data covers 1 Dec 2010 to 9 Dec 2011, so "now" in these views is the
-- LAST DATE IN THE DATA, not today's date.
--
-- Questions answered
--   1  Which products are low on stock?                  V_LOW_STOCK
--   2  Top 10 best-selling products each month?          V_TOP_PRODUCTS_MONTH
--   3  Which customers and countries bring most revenue? V_TOP_CUSTOMERS, V_REVENUE_BY_COUNTRY
--   4  Which products are returned the most?             V_RETURN_RATE
--   5  How do sales change by month and weekday?         V_SALES_BY_MONTH, V_SALES_BY_WEEKDAY
--   6  Which products have not sold for 90 days?         V_SLOW_MOVING
--  Prediction (analysis of historical data)
--      Monthly sales trend and 3-month forecast          V_SALES_FORECAST
--      Days of stock left and suggested order quantity   V_STOCKOUT_FORECAST
--
-- Dependencies (created in scripts 01-04):
--   tables : invoice, invoice_line, product, customer, country,
--            stock_level, reorder_alert, return_item
--   views  : v_product_stock
--   package: pkg_stock (procedure refresh_alert)
--   roles  : retail_analyst, retail_manager, retail_admin
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- Open a reorder alert for every product already below its reorder level
-- (the load did not create alerts; this does it once and can be repeated safely)
-- NOTE: refresh_alert is expected to be idempotent, i.e. it opens an alert only
-- if the product is below its reorder level and none is already OPEN.
BEGIN
  FOR r IN (SELECT product_id FROM stock_level) LOOP
    pkg_stock.refresh_alert(r.product_id);
  END LOOP;
  COMMIT;   -- single commit after the loop: all alerts are saved together
END;
/

-- ---------- 1. low stock ----------
-- Lists products whose status in v_product_stock is 'LOW'.
-- shortfall    = units missing to reach the reorder level.
-- alert_opened = latest time an OPEN reorder alert was raised for the product
--                (NULL if no open alert exists).
CREATE OR REPLACE VIEW v_low_stock AS
SELECT s.stock_code, s.description, s.category_name, s.supplier_name,
       s.qty_on_hand, s.reorder_level,
       s.reorder_level - s.qty_on_hand AS shortfall,
       (SELECT MAX(a.created_at) FROM reorder_alert a
        WHERE  a.product_id = s.product_id AND a.status = 'OPEN') AS alert_opened
FROM   v_product_stock s
WHERE  s.stock_status = 'LOW';

-- ---------- monthly totals (used by several views) ----------
-- One row per month: invoice count, units sold, revenue.
-- complete_month flags whether the whole month is covered by the data, so the
-- forecast can ignore the partial last month (December 2011 ends on the 9th).
CREATE OR REPLACE VIEW v_monthly_sales AS
SELECT TRUNC(i.invoice_date, 'MM')   AS month_start,
       COUNT(DISTINCT i.invoice_id)  AS invoices,   -- DISTINCT: an invoice has many lines
       SUM(l.quantity)               AS units,
       SUM(l.line_total)             AS revenue,
       -- the last month in the data is only partly covered
       -- (a month is complete only if its last day is on or before the last invoice date)
       CASE WHEN LAST_DAY(TRUNC(i.invoice_date, 'MM')) <=
                 (SELECT TRUNC(MAX(invoice_date)) FROM invoice)
            THEN 'Y' ELSE 'N' END    AS complete_month
FROM   invoice i
JOIN   invoice_line l ON l.invoice_id = i.invoice_id
GROUP  BY TRUNC(i.invoice_date, 'MM');

-- ---------- 5. sales by month and by weekday ----------
-- Display version of v_monthly_sales: month as text (YYYY-MM), revenue rounded.
CREATE OR REPLACE VIEW v_sales_by_month AS
SELECT TO_CHAR(month_start, 'YYYY-MM') AS month, invoices, units,
       ROUND(revenue, 2) AS revenue, complete_month
FROM   v_monthly_sales;

-- Weekday number = (date - Monday of that ISO week) + 1, so it does not depend
-- on the session's NLS_TERRITORY (1 = Monday ... 7 = Sunday).
-- The day name is forced to English for the same reason; FM removes padding.
-- Both expressions are repeated in GROUP BY because aliases are not allowed there.
CREATE OR REPLACE VIEW v_sales_by_weekday AS
SELECT TRUNC(i.invoice_date) - TRUNC(i.invoice_date, 'IW') + 1 AS weekday_no,   -- 1 = Monday
       TO_CHAR(i.invoice_date, 'FMDAY', 'NLS_DATE_LANGUAGE=ENGLISH')    AS weekday,
       COUNT(DISTINCT i.invoice_id)                                    AS invoices,
       SUM(l.quantity)                                                 AS units,
       ROUND(SUM(l.line_total), 2)                                     AS revenue
FROM   invoice i
JOIN   invoice_line l ON l.invoice_id = i.invoice_id
GROUP  BY TRUNC(i.invoice_date) - TRUNC(i.invoice_date, 'IW') + 1,
          TO_CHAR(i.invoice_date, 'FMDAY', 'NLS_DATE_LANGUAGE=ENGLISH');

-- ---------- 2. top 10 products each month ----------
-- Inner query: revenue per product per month, ranked inside each month.
-- ROW_NUMBER (not RANK) gives exactly 10 rows per month, even when revenues tie.
-- The rank is filtered in an outer query because analytic functions cannot be
-- used directly in WHERE.
CREATE OR REPLACE VIEW v_top_products_month AS
SELECT TO_CHAR(month_start, 'YYYY-MM') AS month, rank_in_month,
       stock_code, description, units, ROUND(revenue, 2) AS revenue
FROM  (SELECT TRUNC(i.invoice_date, 'MM') AS month_start,
              p.stock_code, p.description,
              SUM(l.quantity)   AS units,
              SUM(l.line_total) AS revenue,
              ROW_NUMBER() OVER (PARTITION BY TRUNC(i.invoice_date, 'MM')
                                 ORDER BY SUM(l.line_total) DESC) AS rank_in_month
       FROM   invoice_line l
       JOIN   invoice i ON i.invoice_id = l.invoice_id
       JOIN   product p ON p.product_id = l.product_id
       GROUP  BY TRUNC(i.invoice_date, 'MM'), p.stock_code, p.description)
WHERE  rank_in_month <= 10;

-- ---------- 3. revenue by country and top customers ----------
-- RATIO_TO_REPORT(...) OVER () gives each country's share of the grand total;
-- times 100 it becomes pct_of_revenue. It is evaluated AFTER the GROUP BY.
-- Country here is the country stored on the INVOICE (where the sale was made).
CREATE OR REPLACE VIEW v_revenue_by_country AS
SELECT co.country_name,
       COUNT(DISTINCT i.invoice_id)  AS invoices,
       SUM(l.quantity)               AS units,
       ROUND(SUM(l.line_total), 2)   AS revenue,
       ROUND(100 * RATIO_TO_REPORT(SUM(l.line_total)) OVER (), 1) AS pct_of_revenue
FROM   invoice i
JOIN   invoice_line l ON l.invoice_id = i.invoice_id
JOIN   country co     ON co.country_id = i.country_id
GROUP  BY co.country_name;

-- registered customers only (the GUEST placeholder is left out)
-- customer_id 0 = GUEST (sales without a customer account), excluded by
-- customer_id <> 0. Only the top 20 are kept; use FETCH FIRST n ROWS ONLY
-- when querying for a shorter list.
-- Country here is the customer's HOME country (customer.country_id), which can
-- differ from the invoice country used in v_revenue_by_country.
CREATE OR REPLACE VIEW v_top_customers AS
SELECT customer_id, country_name, invoices, units, revenue, rank_no
FROM  (SELECT i.customer_id, co.country_name,
              COUNT(DISTINCT i.invoice_id)  AS invoices,
              SUM(l.quantity)               AS units,
              ROUND(SUM(l.line_total), 2)   AS revenue,
              ROW_NUMBER() OVER (ORDER BY SUM(l.line_total) DESC) AS rank_no
       FROM   invoice i
       JOIN   invoice_line l ON l.invoice_id = i.invoice_id
       JOIN   customer c     ON c.customer_id = i.customer_id
       JOIN   country co     ON co.country_id = c.country_id
       WHERE  i.customer_id <> 0
       GROUP  BY i.customer_id, co.country_name)
WHERE  rank_no <= 20;

-- ---------- 4. return rate by product ----------
-- return_rate_pct = returned units / sold units * 100.
-- Sold and returned units are summed in separate subqueries BEFORE joining, so
-- rows are not multiplied (joining lines to returns directly would inflate totals).
-- LEFT JOIN keeps products that were never returned (NVL turns NULL into 0).
-- REJECTED returns are not counted because the goods were not accepted back.
-- NEW: return_lines = number of return records (COUNT(*)), shown beside the
--      units so a few large returns can be told apart from many small ones.
CREATE OR REPLACE VIEW v_return_rate AS
SELECT p.stock_code, p.description,
       s.sold_units,
       NVL(r.returned_units, 0) AS returned_units,
       NVL(r.return_lines, 0)   AS return_lines,
       ROUND(100 * NVL(r.returned_units, 0) / s.sold_units, 1) AS return_rate_pct
FROM   product p
JOIN  (SELECT product_id, SUM(quantity) AS sold_units
       FROM   invoice_line GROUP BY product_id) s ON s.product_id = p.product_id
LEFT  JOIN (SELECT product_id, SUM(quantity) AS returned_units, COUNT(*) AS return_lines
            FROM   return_item WHERE status <> 'REJECTED' GROUP BY product_id) r
       ON r.product_id = p.product_id
WHERE  s.sold_units >= 50;       -- ignore products with too few sales to judge

-- ---------- 6. products not sold for 90 days (before the end of the data) ----------
-- ref       : the last invoice date in the data (our "today").
-- last_sale : the most recent sale date for each product.
-- A product is listed if it has NEVER sold (LEFT JOIN gives NULL) or if its
-- last sale is more than 90 days before the end of the data.
-- NEW: sale_status explains each row in words. A never-sold product has
--      days_since_last_sale = NULL; it appears only because of return records
--      (it has no sale in the period), so the label says so.
CREATE OR REPLACE VIEW v_slow_moving AS
WITH ref AS (SELECT MAX(invoice_date) AS data_end FROM invoice),
     last_sale AS (SELECT l.product_id, MAX(i.invoice_date) AS last_sale_date
                   FROM   invoice_line l
                   JOIN   invoice i ON i.invoice_id = l.invoice_id
                   GROUP  BY l.product_id)
SELECT p.stock_code, p.description, sl.qty_on_hand, ls.last_sale_date,
       TRUNC(ref.data_end) - TRUNC(ls.last_sale_date) AS days_since_last_sale,
       CASE WHEN ls.last_sale_date IS NULL THEN 'NO SALES IN PERIOD (returns only)'
            ELSE 'NOT SOLD FOR 90+ DAYS' END AS sale_status
FROM   product p
JOIN   stock_level sl ON sl.product_id = p.product_id
LEFT   JOIN last_sale ls ON ls.product_id = p.product_id
CROSS  JOIN ref
WHERE  ls.last_sale_date IS NULL
   OR  TRUNC(ref.data_end) - TRUNC(ls.last_sale_date) > 90;

-- ---------- PREDICTION 1: monthly revenue trend and 3-month forecast ----------
-- Straight-line trend (linear regression) over the complete months.
-- Limitation: only 12 complete months of history, so seasonality is not modelled.
-- Steps:
--   m      : complete months only, numbered t = 1, 2, 3 ... (the x-axis).
--   r      : fits revenue = intercept + slope * t with REGR_SLOPE/REGR_INTERCEPT,
--            and remembers the last t and last month.
--   actual : real revenue, a 3-month moving average (current + 2 previous
--            months, smooths short-term noise) and the fitted trend line.
--   future : next 3 months (t = last_t + 1..3) predicted from the same line.
-- ACTUAL rows have revenue; FORECAST rows have only trend_value (revenue is NULL).
-- NEW: same_month_last_year gives a seasonal reference to compare with the
--      straight-line forecast. For a forecast month with number t, the same
--      month one year earlier is t - 12 in m. It is NULL on ACTUAL rows, and
--      also NULL on forecast rows if that earlier month is not in the data.
CREATE OR REPLACE VIEW v_sales_forecast AS
WITH m AS (
  SELECT month_start, revenue, ROW_NUMBER() OVER (ORDER BY month_start) AS t
  FROM   v_monthly_sales
  WHERE  complete_month = 'Y'),
r AS (
  SELECT REGR_SLOPE(revenue, t)     AS slope,
         REGR_INTERCEPT(revenue, t) AS intercept,
         MAX(t)                     AS last_t,
         MAX(month_start)           AS last_month
  FROM   m),
actual AS (
  SELECT m.month_start, 'ACTUAL' AS kind, ROUND(m.revenue, 2) AS revenue,
         ROUND(AVG(m.revenue) OVER (ORDER BY m.t ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS moving_avg_3m,
         ROUND(r.intercept + r.slope * m.t, 2) AS trend_value,
         CAST(NULL AS NUMBER) AS same_month_last_year   -- not needed for past months
  FROM   m CROSS JOIN r),
future AS (
  -- CONNECT BY LEVEL <= 3 generates the numbers 1, 2, 3 (months ahead)
  SELECT ADD_MONTHS(r.last_month, n.lvl) AS month_start, 'FORECAST' AS kind,
         CAST(NULL AS NUMBER) AS revenue, CAST(NULL AS NUMBER) AS moving_avg_3m,
         ROUND(r.intercept + r.slope * (r.last_t + n.lvl), 2) AS trend_value,
         -- actual revenue of the same calendar month 12 months earlier
         (SELECT ROUND(m2.revenue, 2) FROM m m2 WHERE m2.t = r.last_t + n.lvl - 12) AS same_month_last_year
  FROM   r CROSS JOIN (SELECT LEVEL AS lvl FROM dual CONNECT BY LEVEL <= 3) n)
SELECT TO_CHAR(month_start, 'YYYY-MM') AS month, kind, revenue, moving_avg_3m, trend_value, same_month_last_year
FROM  (SELECT * FROM actual UNION ALL SELECT * FROM future);

-- ---------- PREDICTION 2: days of stock left and suggested order ----------
-- Average daily sales over the last 90 days of the data. The current stock
-- level is the generated one (see the load report notes).
-- avg_daily_units     = units sold in the last 90 days / 90.
-- days_of_stock_left  = qty_on_hand / avg_daily_units
--                       (NULL when nothing sold, to avoid dividing by zero).
-- suggested_order_qty = units needed to cover 30 days of sales minus what is
--                       already in stock; GREATEST(...,0) prevents negatives.
CREATE OR REPLACE VIEW v_stockout_forecast AS
WITH ref AS (SELECT MAX(invoice_date) AS data_end FROM invoice),
     recent AS (SELECT l.product_id, SUM(l.quantity) AS units_90d
                FROM   invoice_line l
                JOIN   invoice i ON i.invoice_id = l.invoice_id
                CROSS  JOIN ref
                WHERE  i.invoice_date > ref.data_end - 90
                GROUP  BY l.product_id)
SELECT p.stock_code, p.description, sl.qty_on_hand, p.reorder_level,
       ROUND(NVL(r.units_90d, 0) / 90, 2) AS avg_daily_units,
       CASE WHEN NVL(r.units_90d, 0) = 0 THEN NULL
            ELSE ROUND(sl.qty_on_hand / (r.units_90d / 90), 1) END AS days_of_stock_left,
       -- order enough to cover 30 days of sales
       GREATEST(CEIL(NVL(r.units_90d, 0) / 90 * 30) - sl.qty_on_hand, 0) AS suggested_order_qty
FROM   product p
JOIN   stock_level sl ON sl.product_id = p.product_id
LEFT   JOIN recent r  ON r.product_id = p.product_id;   -- LEFT: keep products with no recent sales

-- ---------- who may read what ----------
-- Role-based access: analysts, managers and admins can read all insight views.
GRANT SELECT ON v_low_stock           TO retail_analyst, retail_manager, retail_admin;
GRANT SELECT ON v_sales_by_month      TO retail_analyst, retail_manager, retail_admin;
GRANT SELECT ON v_sales_by_weekday    TO retail_analyst, retail_manager, retail_admin;
GRANT SELECT ON v_top_products_month  TO retail_analyst, retail_manager, retail_admin;
GRANT SELECT ON v_revenue_by_country  TO retail_analyst, retail_manager, retail_admin;
GRANT SELECT ON v_return_rate         TO retail_analyst, retail_manager, retail_admin;
GRANT SELECT ON v_slow_moving         TO retail_analyst, retail_manager, retail_admin;
GRANT SELECT ON v_sales_forecast      TO retail_analyst, retail_manager, retail_admin;
GRANT SELECT ON v_stockout_forecast   TO retail_analyst, retail_manager, retail_admin;
-- customer ids: managers and admins only, not analysts
-- (customer ids are personal data, so analysts do not get this view)
GRANT SELECT ON v_top_customers       TO retail_manager, retail_admin;

-- ---------------------------------------------------------------------
-- RESULT CHECKS
-- ---------------------------------------------------------------------
-- 1. low stock (most short first)
SELECT * FROM v_low_stock ORDER BY shortfall DESC FETCH FIRST 10 ROWS ONLY;

-- 2. top 10 products in one month
SELECT * FROM v_top_products_month WHERE month = '2011-11' ORDER BY rank_in_month;

-- 3. revenue by country (top 10) and top customers
SELECT * FROM v_revenue_by_country ORDER BY revenue DESC FETCH FIRST 10 ROWS ONLY;
SELECT * FROM v_top_customers ORDER BY rank_no FETCH FIRST 10 ROWS ONLY;

-- 4. highest return rates
SELECT * FROM v_return_rate ORDER BY return_rate_pct DESC FETCH FIRST 10 ROWS ONLY;

-- 5. sales by month and by weekday
SELECT * FROM v_sales_by_month ORDER BY month;
SELECT * FROM v_sales_by_weekday ORDER BY weekday_no;

-- 6. products not sold for 90 days
-- NULLS LAST: products that actually sold earlier (longest idle first) come
-- first; never-sold products (NULL days) are listed at the end.
SELECT * FROM v_slow_moving ORDER BY days_since_last_sale DESC NULLS LAST FETCH FIRST 10 ROWS ONLY;

-- prediction
-- compare trend_value with same_month_last_year on the FORECAST rows
SELECT * FROM v_sales_forecast ORDER BY month;
-- products that will run out soonest (products with no recent sales are skipped)
SELECT * FROM v_stockout_forecast
WHERE  days_of_stock_left IS NOT NULL
ORDER  BY days_of_stock_left FETCH FIRST 10 ROWS ONLY;