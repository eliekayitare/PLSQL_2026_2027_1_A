-- Step 28.6: Verify the five busiest pickup hours in January 2025
SET PAGESIZE 100
SET LINESIZE 120

COLUMN hour_label     FORMAT A10
COLUMN pickup_trips   FORMAT 9,999,999
COLUMN pct_of_january FORMAT 990.00
COLUMN january_total  FORMAT 9,999,999

WITH hourly_pickups AS (
    SELECT
        TO_CHAR(pickup_datetime, 'HH24') AS pickup_hour,
        COUNT(*) AS pickup_trips
    FROM taxi_trips
    WHERE pickup_datetime >= TIMESTAMP '2025-01-01 00:00:00'
      AND pickup_datetime <  TIMESTAMP '2025-02-01 00:00:00'
    GROUP BY TO_CHAR(pickup_datetime, 'HH24')
)
SELECT
    pickup_hour || ':00' AS hour_label,
    pickup_trips,
    ROUND(100 * pickup_trips / SUM(pickup_trips) OVER (), 2) AS pct_of_january,
    SUM(pickup_trips) OVER () AS january_total
FROM hourly_pickups
ORDER BY pickup_trips DESC, pickup_hour
FETCH FIRST 5 ROWS ONLY;