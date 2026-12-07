-- Phase 9. Run as COLDCHAIN_XEPDB1, F5.
-- DEMO PREPARATION: empties ONLY the weather side of the project so you can re-load it live:
--   1) run this script            (weather tables become empty)
--   2) python python/load_staging.py   (copies the raw CSV into WEATHER_STAGING, ~1 minute)
--   3) website > Admin > "Clean & load newest run"   (PL/SQL cleans and loads)
--   4) website > Admin > "Run predictions"
-- Batches, readings, alerts, users and the audit history are NOT touched.
-- (While the weather is empty, the Analytics Q3 and Q5 sections are empty - that is expected.)
SET SERVEROUTPUT ON

DELETE FROM prediction_eval;
DELETE FROM weather_predictions;
DELETE FROM district_weather;
DELETE FROM weather_rejects;
DELETE FROM weather_staging;
DELETE FROM load_runs;
COMMIT;

SELECT 'district_weather' AS tbl, COUNT(*) AS rows_left FROM district_weather
UNION ALL SELECT 'weather_staging',    COUNT(*) FROM weather_staging
UNION ALL SELECT 'weather_rejects',    COUNT(*) FROM weather_rejects
UNION ALL SELECT 'load_runs',          COUNT(*) FROM load_runs
UNION ALL SELECT 'weather_predictions',COUNT(*) FROM weather_predictions
UNION ALL SELECT 'prediction_eval',    COUNT(*) FROM prediction_eval;
-- Expected: every row_left is 0
