SET LINESIZE 180
SET PAGESIZE 150

COLUMN pickup_day FORMAT A12
COLUMN sequence_name FORMAT A35
COLUMN constraint_name FORMAT A35
COLUMN search_condition_vc FORMAT A100

PROMPT 1. DAILY PICKUP COVERAGE FOR JANUARY 2025

WITH calendar_days AS (
    SELECT DATE '2025-01-01' + LEVEL - 1 AS pickup_day
    FROM dual
    CONNECT BY LEVEL <= 31
),
daily_trips AS (
    SELECT
        TRUNC(pickup_datetime) AS pickup_day,
        COUNT(*) AS pickup_trips,
        COUNT(DISTINCT pu_location_id) AS pickup_zones
    FROM taxi_trips
    WHERE pickup_datetime >= TIMESTAMP '2025-01-01 00:00:00'
      AND pickup_datetime <  TIMESTAMP '2025-02-01 00:00:00'
    GROUP BY TRUNC(pickup_datetime)
)
SELECT
    TO_CHAR(c.pickup_day, 'YYYY-MM-DD') AS pickup_day,
    NVL(d.pickup_trips, 0) AS pickup_trips,
    NVL(d.pickup_zones, 0) AS pickup_zones
FROM calendar_days c
LEFT JOIN daily_trips d ON d.pickup_day = c.pickup_day
ORDER BY c.pickup_day;

PROMPT 2. EXISTING PREDICTION SEQUENCES

SELECT sequence_name
FROM user_sequences
WHERE sequence_name LIKE '%PREDICT%'
   OR sequence_name LIKE '%FORECAST%'
ORDER BY sequence_name;

PROMPT 3. PREDICTION BUSINESS CONSTRAINTS

SELECT table_name, constraint_name, search_condition_vc
FROM user_constraints
WHERE table_name IN ('PREDICTION_RUNS', 'DEMAND_FORECASTS')
  AND constraint_type = 'C'
  AND constraint_name NOT LIKE 'SYS_%'
ORDER BY table_name, constraint_name;