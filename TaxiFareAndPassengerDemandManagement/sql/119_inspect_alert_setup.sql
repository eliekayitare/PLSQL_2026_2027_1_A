SET LINESIZE 180
SET PAGESIZE 100

COLUMN zone_name FORMAT A35
COLUMN forecast_day FORMAT A12
COLUMN rule_name FORMAT A30
COLUMN metric_name FORMAT A25
COLUMN comparison_operator FORMAT A5

PROMPT 1. FEBRUARY FORECAST DISTRIBUTION

SELECT
    COUNT(*) AS forecast_rows,
    COUNT(CASE WHEN predicted_pickups = 0 THEN 1 END) AS zero_predictions,
    MIN(predicted_pickups) AS minimum_pickups,
    PERCENTILE_DISC(0.90) WITHIN GROUP (
        ORDER BY predicted_pickups
    ) AS p90_pickups,
    PERCENTILE_DISC(0.95) WITHIN GROUP (
        ORDER BY predicted_pickups
    ) AS p95_pickups,
    PERCENTILE_DISC(0.99) WITHIN GROUP (
        ORDER BY predicted_pickups
    ) AS p99_pickups,
    MAX(predicted_pickups) AS maximum_pickups
FROM demand_forecasts
WHERE run_id = 6;

PROMPT 2. TEN HIGHEST ZONE-DAY FORECASTS

SELECT
    TO_CHAR(f.forecast_period_start, 'YYYY-MM-DD') AS forecast_day,
    z.zone_name,
    f.location_id,
    f.predicted_pickups
FROM demand_forecasts f
JOIN taxi_zones z ON z.location_id = f.location_id
WHERE f.run_id = 6
ORDER BY f.predicted_pickups DESC,
         f.forecast_period_start,
         f.location_id
FETCH FIRST 10 ROWS ONLY;

PROMPT 3. EXISTING ALERT RULES

SELECT
    rule_id,
    rule_name,
    metric_name,
    comparison_operator,
    threshold_value,
    location_id,
    is_active
FROM alert_rules
ORDER BY rule_id;

PROMPT 4. EXISTING ALERT RECORDS

SELECT
    COUNT(*) AS alert_records,
    NVL(MAX(alert_id), 0) AS highest_alert_id
FROM alerts;