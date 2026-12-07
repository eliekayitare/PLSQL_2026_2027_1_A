-- Step 28.10: Summarize accepted trips by pickup zone and calendar hour

CREATE OR REPLACE VIEW VW_ANALYTICS_ZONE_HOUR AS
SELECT
    TRUNC(pickup_datetime, 'HH24') AS pickup_hour,
    pu_location_id,
    COUNT(*)                       AS pickup_trips,
    SUM(fare_amount)               AS total_fare_usd,
    COUNT(fare_amount)             AS trips_with_fare,
    SUM(trip_distance)             AS total_distance_miles,
    COUNT(trip_distance)           AS trips_with_distance
FROM taxi_trips
GROUP BY
    TRUNC(pickup_datetime, 'HH24'),
    pu_location_id;

-- Verify that the view reproduces the January figures from Step 28.8.

SET LINESIZE 120
COLUMN january_trips      FORMAT 9,999,999
COLUMN avg_fare_usd       FORMAT 9,990.00
COLUMN avg_distance_miles FORMAT 9,990.00
COLUMN total_fare_usd     FORMAT 999,999,999,990.00

SELECT
    SUM(pickup_trips) AS january_trips,
    ROUND(
        SUM(total_fare_usd) / NULLIF(SUM(trips_with_fare), 0),
        2
    ) AS avg_fare_usd,
    ROUND(
        SUM(total_distance_miles) / NULLIF(SUM(trips_with_distance), 0),
        2
    ) AS avg_distance_miles,
    SUM(total_fare_usd) AS total_fare_usd
FROM vw_analytics_zone_hour
WHERE pickup_hour >= DATE '2025-01-01'
  AND pickup_hour <  DATE '2025-02-01';