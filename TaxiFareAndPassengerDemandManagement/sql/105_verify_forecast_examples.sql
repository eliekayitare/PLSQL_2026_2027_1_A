SET LINESIZE 160
SET PAGESIZE 100

COLUMN zone_name FORMAT A25
COLUMN location_id FORMAT 999
COLUMN jan_04 FORMAT 999,999
COLUMN jan_11 FORMAT 999,999
COLUMN jan_18 FORMAT 999,999
COLUMN actual_jan_25 FORMAT 999,999
COLUMN previous_week FORMAT 999,999
COLUMN three_week_average FORMAT 999,999

PROMPT FORECAST EXAMPLES FOR 25 JANUARY 2025

WITH zone_counts AS (
    SELECT
        z.location_id,
        z.zone_name,

        SUM(CASE
            WHEN t.pickup_datetime >= TIMESTAMP '2025-01-04 00:00:00'
             AND t.pickup_datetime <  TIMESTAMP '2025-01-05 00:00:00'
            THEN 1 ELSE 0
        END) AS jan_04,

        SUM(CASE
            WHEN t.pickup_datetime >= TIMESTAMP '2025-01-11 00:00:00'
             AND t.pickup_datetime <  TIMESTAMP '2025-01-12 00:00:00'
            THEN 1 ELSE 0
        END) AS jan_11,

        SUM(CASE
            WHEN t.pickup_datetime >= TIMESTAMP '2025-01-18 00:00:00'
             AND t.pickup_datetime <  TIMESTAMP '2025-01-19 00:00:00'
            THEN 1 ELSE 0
        END) AS jan_18,

        SUM(CASE
            WHEN t.pickup_datetime >= TIMESTAMP '2025-01-25 00:00:00'
             AND t.pickup_datetime <  TIMESTAMP '2025-01-26 00:00:00'
            THEN 1 ELSE 0
        END) AS actual_jan_25

    FROM taxi_zones z
    LEFT JOIN taxi_trips t
      ON t.pu_location_id = z.location_id
     AND t.pickup_datetime >= TIMESTAMP '2025-01-04 00:00:00'
     AND t.pickup_datetime <  TIMESTAMP '2025-01-26 00:00:00'
    WHERE z.location_id IN (161, 132)
    GROUP BY z.location_id, z.zone_name
)
SELECT
    location_id,
    zone_name,
    jan_04,
    jan_11,
    jan_18,
    actual_jan_25,
    jan_18 AS previous_week,
    ROUND((jan_04 + jan_11 + jan_18) / 3) AS three_week_average
FROM zone_counts
ORDER BY location_id;