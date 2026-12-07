-- Step 29.2: Inspect accepted trip distances before defining a review rule.

SET LINESIZE 150
SET PAGESIZE 100

COLUMN accepted_trips FORMAT 9,999,999
COLUMN median_miles   FORMAT 999,999,990.00
COLUMN p99_miles      FORMAT 999,999,990.00
COLUMN p999_miles     FORMAT 999,999,990.00
COLUMN max_miles      FORMAT 999,999,990.00

SELECT
    COUNT(*) AS accepted_trips,
    PERCENTILE_DISC(0.50) WITHIN GROUP
        (ORDER BY trip_distance) AS median_miles,
    PERCENTILE_DISC(0.99) WITHIN GROUP
        (ORDER BY trip_distance) AS p99_miles,
    PERCENTILE_DISC(0.999) WITHIN GROUP
        (ORDER BY trip_distance) AS p999_miles,
    MAX(trip_distance) AS max_miles
FROM taxi_trips;