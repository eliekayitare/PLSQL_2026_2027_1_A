-- Step 29.3: Evaluate possible distance-review thresholds
SET LINESIZE 160
SET PAGESIZE 100

-- 1. How many accepted trips exceed each candidate threshold?
SELECT
    COUNT(CASE WHEN trip_distance > 30  THEN 1 END) AS over_30_miles,
    COUNT(CASE WHEN trip_distance > 50  THEN 1 END) AS over_50_miles,
    COUNT(CASE WHEN trip_distance > 100 THEN 1 END) AS over_100_miles
FROM taxi_trips;

-- 2. Compare the five largest accepted distances with their staging values.
COLUMN raw_distance   FORMAT A20
COLUMN accepted_miles FORMAT 999,999,990.000
COLUMN duration_min   FORMAT 999,990.00
COLUMN fare_usd       FORMAT 999,999,990.00

WITH longest_trips AS (
    SELECT
        trip_id,
        staging_id,
        trip_distance,
        trip_duration_minutes,
        fare_amount
    FROM taxi_trips
    ORDER BY trip_distance DESC NULLS LAST, trip_id
    FETCH FIRST 5 ROWS ONLY
)
SELECT
    t.trip_id,
    s.raw_trip_distance     AS raw_distance,
    t.trip_distance         AS accepted_miles,
    t.trip_duration_minutes AS duration_min,
    t.fare_amount           AS fare_usd
FROM longest_trips t
JOIN stg_taxi_trips s
    ON s.staging_id = t.staging_id
ORDER BY t.trip_distance DESC, t.trip_id;