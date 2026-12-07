-- Step 29.6: Trace two unusual accepted trips to their staging records
SET LINESIZE 180
SET PAGESIZE 100

COLUMN example       FORMAT A18
COLUMN pickup_date   FORMAT A10
COLUMN raw_fare      FORMAT A16
COLUMN accepted_fare FORMAT 999,999,990.00
COLUMN raw_total     FORMAT A16
COLUMN accepted_total FORMAT 999,999,990.00

WITH highest_fare AS (
    SELECT trip_id
    FROM taxi_trips
    ORDER BY fare_amount DESC NULLS LAST, trip_id
    FETCH FIRST 1 ROW ONLY
),
lowest_total AS (
    SELECT trip_id
    FROM taxi_trips
    ORDER BY total_amount ASC NULLS LAST, trip_id
    FETCH FIRST 1 ROW ONLY
),
examples AS (
    SELECT 'Highest base fare' AS example, trip_id FROM highest_fare
    UNION ALL
    SELECT 'Lowest total' AS example, trip_id FROM lowest_total
)
SELECT
    e.example,
    t.trip_id,
    t.staging_id,
    TO_CHAR(t.pickup_datetime, 'YYYY-MM-DD') AS pickup_date,
    s.raw_fare_amount  AS raw_fare,
    t.fare_amount      AS accepted_fare,
    s.raw_total_amount AS raw_total,
    t.total_amount     AS accepted_total
FROM examples e
JOIN taxi_trips t
    ON t.trip_id = e.trip_id
JOIN stg_taxi_trips s
    ON s.staging_id = t.staging_id
ORDER BY e.example;