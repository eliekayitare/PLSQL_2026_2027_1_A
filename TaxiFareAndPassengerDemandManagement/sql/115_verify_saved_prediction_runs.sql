SET LINESIZE 180
SET PAGESIZE 100

COLUMN model_name FORMAT A22
COLUMN period_start FORMAT A12
COLUMN period_end_excl FORMAT A15
COLUMN run_status FORMAT A10
COLUMN forecasts FORMAT 9,999,999
COLUMN mae FORMAT 999,990.00
COLUMN rmse FORMAT 999,990.00
COLUMN forecast_day FORMAT A12
COLUMN zones FORMAT 999,999
COLUMN predicted_pickups FORMAT 999,999,999

PROMPT 1. SAVED PREDICTION RUNS

SELECT
    r.run_id,
    r.model_name,
    TO_CHAR(r.test_start_date, 'YYYY-MM-DD') AS period_start,
    TO_CHAR(r.test_end_date, 'YYYY-MM-DD') AS period_end_excl,
    r.run_status,
    COUNT(f.forecast_id) AS forecasts,
    r.mae,
    r.rmse
FROM prediction_runs r
LEFT JOIN demand_forecasts f ON f.run_id = r.run_id
WHERE r.run_id IN (4, 5, 6)
GROUP BY
    r.run_id,
    r.model_name,
    r.test_start_date,
    r.test_end_date,
    r.run_status,
    r.mae,
    r.rmse
ORDER BY r.run_id;

PROMPT 2. FEBRUARY FORECAST - DAILY TOTALS ACROSS ZONES

SELECT
    f.run_id,
    TO_CHAR(f.forecast_period_start, 'YYYY-MM-DD') AS forecast_day,
    COUNT(*) AS zones,
    SUM(f.predicted_pickups) AS predicted_pickups
FROM demand_forecasts f
WHERE f.run_id = 6
GROUP BY f.run_id, f.forecast_period_start
ORDER BY f.forecast_period_start;