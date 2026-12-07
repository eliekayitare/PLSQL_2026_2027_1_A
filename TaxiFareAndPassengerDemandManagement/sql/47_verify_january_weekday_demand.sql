-- Step 28.7: Compare pickup demand by weekday in January 2025
SET PAGESIZE 100
SET LINESIZE 120

COLUMN weekday           FORMAT A10
COLUMN days_observed     FORMAT 99
COLUMN total_pickups     FORMAT 9,999,999
COLUMN avg_daily_pickups FORMAT 999,999

WITH daily_pickups AS (
    SELECT
        TRUNC(pickup_datetime) AS pickup_date,
        COUNT(*) AS pickup_trips
    FROM taxi_trips
    WHERE pickup_datetime >= TIMESTAMP '2025-01-01 00:00:00'
      AND pickup_datetime <  TIMESTAMP '2025-02-01 00:00:00'
    GROUP BY TRUNC(pickup_datetime)
)
SELECT
    TO_CHAR(pickup_date, 'FMDay', 'NLS_DATE_LANGUAGE=English') AS weekday,
    COUNT(*) AS days_observed,
    SUM(pickup_trips) AS total_pickups,
    ROUND(AVG(pickup_trips)) AS avg_daily_pickups
FROM daily_pickups
GROUP BY TO_CHAR(pickup_date, 'FMDay', 'NLS_DATE_LANGUAGE=English')
ORDER BY AVG(pickup_trips) DESC, weekday;