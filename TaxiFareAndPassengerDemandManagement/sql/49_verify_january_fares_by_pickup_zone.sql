-- Step 28.9: Rank January pickup zones by total recorded fare
SET PAGESIZE 100
SET LINESIZE 160

COLUMN borough            FORMAT A15
COLUMN zone_name          FORMAT A45
COLUMN pickup_trips       FORMAT 9,999,999
COLUMN avg_fare_usd       FORMAT 9,990.00
COLUMN zone_fare_usd      FORMAT 999,999,990.00
COLUMN all_zones_fare_usd FORMAT 999,999,990.00

WITH zone_fares AS (
    SELECT
        z.location_id,
        z.borough,
        z.zone_name,
        COUNT(*)                     AS pickup_trips,
        ROUND(AVG(t.fare_amount), 2) AS avg_fare_usd,
        SUM(t.fare_amount)           AS zone_fare_usd
    FROM taxi_trips t
    JOIN taxi_zones z
        ON z.location_id = t.pu_location_id
    WHERE t.pickup_datetime >= TIMESTAMP '2025-01-01 00:00:00'
      AND t.pickup_datetime <  TIMESTAMP '2025-02-01 00:00:00'
    GROUP BY z.location_id, z.borough, z.zone_name
)
SELECT
    location_id,
    borough,
    zone_name,
    pickup_trips,
    avg_fare_usd,
    zone_fare_usd,
    SUM(zone_fare_usd) OVER () AS all_zones_fare_usd
FROM zone_fares
ORDER BY zone_fare_usd DESC, location_id
FETCH FIRST 10 ROWS ONLY;