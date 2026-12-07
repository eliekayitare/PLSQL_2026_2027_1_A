SET LINESIZE 160
SET PAGESIZE 100

COLUMN model_name FORMAT A22
COLUMN zone_days FORMAT 9,999,999
COLUMN zero_actual_days FORMAT 9,999,999
COLUMN mae FORMAT 999,999,990.00
COLUMN rmse FORMAT 999,999,990.00

PROMPT HISTORICAL FORECAST COMPARISON - 25 TO 31 JANUARY 2025

WITH daily_counts AS (
    -- Actual daily pickups by zone, including training and test dates.
    SELECT
        pu_location_id AS location_id,
        TRUNC(pickup_datetime) AS pickup_day,
        COUNT(*) AS pickup_count
    FROM taxi_trips
    WHERE pickup_datetime >= TIMESTAMP '2025-01-04 00:00:00'
      AND pickup_datetime <  TIMESTAMP '2025-02-01 00:00:00'
    GROUP BY
        pu_location_id,
        TRUNC(pickup_datetime)
),
test_days AS (
    SELECT DATE '2025-01-25' + LEVEL - 1 AS pickup_day
    FROM dual
    CONNECT BY LEVEL <= 7
),
zone_days AS (
    -- Build one row for every zone and every test day.
    SELECT
        z.location_id,
        d.pickup_day
    FROM taxi_zones z
    CROSS JOIN test_days d
),
comparison_data AS (
    SELECT
        zd.location_id,
        zd.pickup_day,
        NVL(actual.pickup_count, 0) AS actual_pickups,
        NVL(week_1.pickup_count, 0) AS pickups_7_days_ago,
        NVL(week_2.pickup_count, 0) AS pickups_14_days_ago,
        NVL(week_3.pickup_count, 0) AS pickups_21_days_ago
    FROM zone_days zd
    LEFT JOIN daily_counts actual
      ON actual.location_id = zd.location_id
     AND actual.pickup_day = zd.pickup_day
    LEFT JOIN daily_counts week_1
      ON week_1.location_id = zd.location_id
     AND week_1.pickup_day = zd.pickup_day - 7
    LEFT JOIN daily_counts week_2
      ON week_2.location_id = zd.location_id
     AND week_2.pickup_day = zd.pickup_day - 14
    LEFT JOIN daily_counts week_3
      ON week_3.location_id = zd.location_id
     AND week_3.pickup_day = zd.pickup_day - 21
),
model_predictions AS (
    SELECT
        'PREVIOUS_WEEK' AS model_name,
        actual_pickups,
        pickups_7_days_ago AS predicted_pickups
    FROM comparison_data

    UNION ALL

    SELECT
        'THREE_WEEK_AVERAGE' AS model_name,
        actual_pickups,
        ROUND(
            (pickups_7_days_ago +
             pickups_14_days_ago +
             pickups_21_days_ago) / 3
        ) AS predicted_pickups
    FROM comparison_data
)
SELECT
    model_name,
    COUNT(*) AS zone_days,
    COUNT(CASE WHEN actual_pickups = 0 THEN 1 END) AS zero_actual_days,
    ROUND(AVG(ABS(predicted_pickups - actual_pickups)), 2) AS mae,
    ROUND(
        SQRT(AVG(POWER(predicted_pickups - actual_pickups, 2))),
        2
    ) AS rmse
FROM model_predictions
GROUP BY model_name
ORDER BY model_name;