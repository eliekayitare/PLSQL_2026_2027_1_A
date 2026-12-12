-- 12_test_forecast.sql
-- Purpose: run the prediction and show the results.
-- Run as TRADE_APP.

SET SERVEROUTPUT ON

-- 1. Run the prediction on series 1 
EXEC forecast_pkg.run_forecast(1);

-- 2. Rows saved, per method 
SELECT method, COUNT(*) FROM forecast WHERE series_id = 1 GROUP BY method;

-- 3. Actual against both predictions, last 6 months
SELECT t.month_start, t.trade_value AS actual,
MAX(CASE WHEN f.method = 'Moving Average' THEN ROUND(f.predicted_value) END) AS moving_avg,
MAX(CASE WHEN f.method = 'Linear Regression' THEN ROUND(f.predicted_value) END) AS linear_reg
FROM trade_record t
JOIN forecast f ON f.series_id = t.series_id AND f.month_start = t.month_start
WHERE t.series_id = 1
GROUP BY t.month_start, t.trade_value
ORDER BY t.month_start DESC FETCH FIRST 6 ROWS ONLY;

-- 4. A clear error: find a series with fewer than 15 months, then run it
SELECT series_id, COUNT(*) AS months FROM trade_record
WHERE status <> 'No Data' GROUP BY series_id
HAVING COUNT(*) < 15 FETCH FIRST 1 ROWS ONLY;

-- then: EXEC forecast_pkg.
-- run_forecast
EXEC forecast_pkg.run_forecast(12);