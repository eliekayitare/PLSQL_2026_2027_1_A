-- =====================================================================
-- Retail Sales and Inventory Control System
-- Script 09: PREDICTION - compare two methods and use the better one to warn users
-- Run as RETAIL_APP in XEPDB1 with F5, after script 08.
--
-- What is predicted: the units each product will sell in the next 30 days.
-- Two methods are compared by a BACK-TEST: pretend today is 30 days before the end of
-- the data, predict those 30 days, then compare with what really sold.
--   Method A  average daily sales of the previous 90 days x 30
--   Method B  sales of the last 30 days repeated (recent trend)
-- Error measure: WAPE = total absolute error / total actual sales (lower is better).
-- The method with the lower error is used to predict the next 30 days and to warn
-- users when stock will not last (V_STOCK_WARNINGS, shown on the dashboard and to the chatbot).
--
-- Views build on each other:
--   v_demand_backtest -> v_method_comparison -> v_demand_forecast -> v_stock_warnings
-- Everything is a view, so the results are recalculated every time they are queried
-- and always reflect the latest sales and stock.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ---------------------------------------------------------------------
-- 1) BACK-TEST DATA
-- "data_end" is the last sales day in the data (not SYSDATE), so the
-- script works on historical data. Time windows, counted back from data_end:
--
--   day -120 ........ day -60 ........ day -30 ........ day 0 (data_end)
--   |<------ units_prev_90 (method A input) ------>|
--                     |<-- units_prev_30 -->|            (method B input)
--                                           |<- actual_30 ->|  (what really sold)
--
-- Conditions use "> start AND <= end" so no day is counted in two windows.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_demand_backtest AS
WITH ref AS (SELECT TRUNC(MAX(invoice_date)) AS data_end FROM invoice),   -- last day with sales
     sales AS (SELECT l.product_id, TRUNC(i.invoice_date) AS d, l.quantity  -- one row per sale line, by day
               FROM   invoice_line l
               JOIN   invoice i ON i.invoice_id = l.invoice_id)
SELECT p.stock_code, p.description,
       -- conditional aggregation: one pass over the sales fills all three windows
       SUM(CASE WHEN s.d >  r.data_end - 120 AND s.d <= r.data_end - 30 THEN s.quantity ELSE 0 END) AS units_prev_90,
       SUM(CASE WHEN s.d >  r.data_end - 60  AND s.d <= r.data_end - 30 THEN s.quantity ELSE 0 END) AS units_prev_30,
       SUM(CASE WHEN s.d >  r.data_end - 30                             THEN s.quantity ELSE 0 END) AS actual_30
FROM   product p
CROSS  JOIN ref r                                -- ref has one row: adds data_end to every row
JOIN   sales s ON s.product_id = p.product_id    -- inner join: products never sold are left out
GROUP  BY p.stock_code, p.description
-- keep only products that sold in the 90-day history, otherwise there is nothing to predict from
HAVING SUM(CASE WHEN s.d > r.data_end - 120 AND s.d <= r.data_end - 30 THEN s.quantity ELSE 0 END) > 0;

-- ---------------------------------------------------------------------
-- 2) METHOD COMPARISON
-- One row per method, built from the back-test:
--   Method A prediction = units_prev_90 / 3   (90 days of sales scaled to 30 days)
--   Method B prediction = units_prev_30       (the last 30 days repeated)
--   mae_units = average absolute error per product, in units
--   wape_pct  = sum of absolute errors / sum of actual sales x 100
-- WAPE is used to choose because, unlike a plain average of percentage
-- errors, it is not distorted by products that sold 0 or 1 unit.
-- NULLIF avoids a division-by-zero error if nothing sold in the test window.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_method_comparison AS
SELECT 'A: average of the previous 90 days' AS method,
       COUNT(*) AS products,
       ROUND(AVG(ABS(units_prev_90 / 3 - actual_30)), 1) AS mae_units,
       ROUND(100 * SUM(ABS(units_prev_90 / 3 - actual_30)) / NULLIF(SUM(actual_30), 0), 1) AS wape_pct
FROM   v_demand_backtest
UNION ALL                                        -- stack the two method rows into one result
SELECT 'B: last 30 days repeated',
       COUNT(*),
       ROUND(AVG(ABS(units_prev_30 - actual_30)), 1),
       ROUND(100 * SUM(ABS(units_prev_30 - actual_30)) / NULLIF(SUM(actual_30), 0), 1)
FROM   v_demand_backtest;

-- ---------------------------------------------------------------------
-- 3) FORECAST
-- the next 30 days, predicted with whichever method had the lower error
--   best   : turns the two comparison rows into one letter, 'A' or 'B'
--            (a tie goes to A because of <=)
--   recent : sales of the last 90 days (u90) and of the last 30 days (u30)
--            per product, now counted up to data_end (the real present)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_demand_forecast AS
WITH ref AS (SELECT TRUNC(MAX(invoice_date)) AS data_end FROM invoice),
     best AS (SELECT CASE WHEN MIN(CASE WHEN method LIKE 'A%' THEN wape_pct END)   -- WAPE of method A
                               <= MIN(CASE WHEN method LIKE 'B%' THEN wape_pct END) -- WAPE of method B
                          THEN 'A' ELSE 'B' END AS m
              FROM   v_method_comparison),
     recent AS (SELECT l.product_id,
                       SUM(l.quantity) AS u90,                                         -- whole 90-day window
                       SUM(CASE WHEN TRUNC(i.invoice_date) > r.data_end - 30 THEN l.quantity ELSE 0 END) AS u30
                FROM   invoice_line l
                JOIN   invoice i ON i.invoice_id = l.invoice_id
                CROSS  JOIN ref r
                WHERE  TRUNC(i.invoice_date) > r.data_end - 90                         -- only the last 90 days
                GROUP  BY l.product_id)
SELECT p.stock_code, p.description, sl.qty_on_hand, b.m AS method_used,
       -- apply the winning method; products with no recent sales predict 0 (NVL)
       ROUND(CASE WHEN b.m = 'A' THEN NVL(rc.u90, 0) / 3 ELSE NVL(rc.u30, 0) END) AS predicted_30d
FROM   product p
JOIN   stock_level sl ON sl.product_id = p.product_id
LEFT   JOIN recent rc ON rc.product_id = p.product_id   -- LEFT JOIN keeps products with no recent sales
CROSS  JOIN best b;                                     -- same method letter on every row

-- ---------------------------------------------------------------------
-- 4) WARNINGS
-- the warning: stock will not last 14 days at the predicted demand
--   daily demand       = predicted_30d / 30
--   days_of_stock_left = qty_on_hand / daily demand
--   CRITICAL : less than 7 days of stock;  WARNING : 7 to 14 days
-- predicted_30d > 0 is filtered first, so the division never divides by zero.
-- The message column is a ready-made sentence for the dashboard and the chatbot.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_stock_warnings AS
SELECT stock_code, description, qty_on_hand, predicted_30d, method_used,
       ROUND(qty_on_hand / (predicted_30d / 30), 1) AS days_of_stock_left,
       CASE WHEN qty_on_hand < predicted_30d / 30 * 7 THEN 'CRITICAL' ELSE 'WARNING' END AS severity,
       'Stock of ' || stock_code || ' ' || description || ' lasts about ' ||
       ROUND(qty_on_hand / (predicted_30d / 30)) || ' days at the predicted demand (' ||
       predicted_30d || ' units in 30 days). Order now.' AS message
FROM   v_demand_forecast
WHERE  predicted_30d > 0                             -- no demand = no warning (and no division by zero)
  AND  qty_on_hand < predicted_30d / 30 * 14;        -- less than 14 days of stock left

-- ---------------------------------------------------------------------
-- Data dictionary comments: stored in the database (USER_TAB_COMMENTS /
-- USER_COL_COMMENTS) so analysts and the chatbot can read what each view means.
-- ---------------------------------------------------------------------
COMMENT ON TABLE v_demand_backtest    IS 'Back-test: demand predicted with two methods 30 days before the end of the data, next to what really sold';
COMMENT ON TABLE v_method_comparison  IS 'Compares the two prediction methods: mae_units = average error per product, wape_pct = total error as percent of actual sales (lower is better)';
COMMENT ON TABLE v_demand_forecast    IS 'Predicted units for the next 30 days per product, using the method with the lower error (method_used A or B)';
COMMENT ON TABLE v_stock_warnings     IS 'Products whose stock will not last 14 days at the predicted demand; severity CRITICAL if under 7 days; message is ready to show to users';
COMMENT ON COLUMN v_method_comparison.wape_pct IS 'Total absolute error divided by total actual sales, in percent; lower is better';
COMMENT ON COLUMN v_stock_warnings.days_of_stock_left IS 'Current stock divided by predicted daily demand';

-- ---------------------------------------------------------------------
-- Read-only access: users and the chatbot account (ai_reader) can only SELECT
-- the results. v_demand_backtest is not granted: it is a working view.
-- ---------------------------------------------------------------------
GRANT SELECT ON v_method_comparison TO retail_analyst, retail_manager, retail_admin, ai_reader;
GRANT SELECT ON v_stock_warnings    TO retail_analyst, retail_manager, retail_admin, ai_reader;
GRANT SELECT ON v_demand_forecast   TO retail_analyst, retail_manager, retail_admin, ai_reader;

-- ---------------------------------------------------------------------
-- RESULT CHECKS (run each with Ctrl+Enter, screenshot, and paste to me)
-- ---------------------------------------------------------------------
-- which method was more accurate? (the row with the lower wape_pct wins)
SELECT * FROM v_method_comparison;

-- first look at the back-test: the 5 best-selling products in the test window
SELECT * FROM v_demand_backtest ORDER BY actual_30 DESC FETCH FIRST 5 ROWS ONLY;

-- the warnings users will see, most urgent first
SELECT severity, stock_code, description, qty_on_hand, predicted_30d, days_of_stock_left, method_used
FROM   v_stock_warnings
ORDER  BY days_of_stock_left
FETCH  FIRST 10 ROWS ONLY;

-- how many products are CRITICAL and how many are WARNING
SELECT severity, COUNT(*) AS products FROM v_stock_warnings GROUP BY severity;