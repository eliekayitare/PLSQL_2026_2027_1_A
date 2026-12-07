-- Step 28.8: Verify January 2025 fare and distance figures
SET PAGESIZE 100
SET LINESIZE 120

COLUMN january_trips      FORMAT 9,999,999
COLUMN avg_fare_usd       FORMAT 9,990.00
COLUMN avg_distance_miles FORMAT 9,990.00
COLUMN total_fare_usd     FORMAT 999,999,999,990.00

SELECT
    COUNT(*)                     AS january_trips,
    ROUND(AVG(fare_amount), 2)   AS avg_fare_usd,
    ROUND(AVG(trip_distance), 2) AS avg_distance_miles,
    SUM(fare_amount)             AS total_fare_usd
FROM taxi_trips
WHERE pickup_datetime >= TIMESTAMP '2025-01-01 00:00:00'
  AND pickup_datetime <  TIMESTAMP '2025-02-01 00:00:00';