SET LINESIZE 180
SET PAGESIZE 100

COLUMN table_name FORMAT A25
COLUMN column_name FORMAT A25
COLUMN data_default FORMAT A45
COLUMN trigger_name FORMAT A35
COLUMN status FORMAT A10

PROMPT 1. EXISTING PREDICTION RECORDS

SELECT
    'PREDICTION_RUNS' AS table_name,
    COUNT(*) AS record_count,
    NVL(MAX(run_id), 0) AS highest_id
FROM prediction_runs

UNION ALL

SELECT
    'DEMAND_FORECASTS' AS table_name,
    COUNT(*) AS record_count,
    NVL(MAX(forecast_id), 0) AS highest_id
FROM demand_forecasts;

PROMPT 2. PREDICTION ID COLUMN SETTINGS

SELECT
    table_name,
    column_name,
    data_type,
    data_precision,
    data_scale,
    identity_column,
    data_default
FROM user_tab_columns
WHERE (table_name = 'PREDICTION_RUNS' AND column_name = 'RUN_ID')
   OR (table_name = 'DEMAND_FORECASTS' AND column_name = 'FORECAST_ID')
ORDER BY table_name;

PROMPT 3. TRIGGERS ON THE PREDICTION TABLES

SELECT table_name, trigger_name, status
FROM user_triggers
WHERE table_name IN ('PREDICTION_RUNS', 'DEMAND_FORECASTS')
ORDER BY table_name, trigger_name;