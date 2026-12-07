-- Step 28.3: Top 10 pickup zones for January 2025
SET LINESIZE 160
SET PAGESIZE 100

COLUMN borough FORMAT A15
COLUMN zone_name FORMAT A45
COLUMN pickup_trips FORMAT 9,999,999
COLUMN pct_of_january FORMAT 990.00

SELECT
    z.location_id,
    z.borough,
    z.zone_name,
    COUNT(*) AS pickup_trips,
    ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_january
FROM taxi_trips t
JOIN taxi_zones z
    ON z.location_id = t.pu_location_id
WHERE t.pickup_datetime >= TIMESTAMP '2025-01-01 00:00:00'
  AND t.pickup_datetime <  TIMESTAMP '2025-02-01 00:00:00'
GROUP BY z.location_id, z.borough, z.zone_name
ORDER BY pickup_trips DESC, z.location_id
FETCH FIRST 10 ROWS ONLY;