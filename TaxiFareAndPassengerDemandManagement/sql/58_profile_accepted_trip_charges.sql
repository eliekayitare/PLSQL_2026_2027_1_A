-- Step 29.5: Profile charge amounts across all accepted taxi trips
SET LINESIZE 160
SET PAGESIZE 100

COLUMN charge_field  FORMAT A24
COLUMN trips_checked FORMAT 9,999,999
COLUMN negative_rows FORMAT 9,999,999
COLUMN missing_rows  FORMAT 9,999,999
COLUMN min_usd       FORMAT 999,999,990.00
COLUMN max_usd       FORMAT 999,999,990.00

SELECT
    charge_field,
    COUNT(*) AS trips_checked,
    COUNT(CASE WHEN amount_usd < 0 THEN 1 END) AS negative_rows,
    COUNT(*) - COUNT(amount_usd) AS missing_rows,
    MIN(amount_usd) AS min_usd,
    MAX(amount_usd) AS max_usd
FROM taxi_trips
UNPIVOT INCLUDE NULLS (
    amount_usd FOR charge_field IN (
        fare_amount           AS 'FARE_AMOUNT',
        tip_amount            AS 'TIP_AMOUNT',
        tolls_amount          AS 'TOLLS_AMOUNT',
        mta_tax               AS 'MTA_TAX',
        extra                 AS 'EXTRA',
        improvement_surcharge AS 'IMPROVEMENT_SURCHARGE',
        congestion_surcharge  AS 'CONGESTION_SURCHARGE',
        airport_fee           AS 'AIRPORT_FEE',
        cbd_congestion_fee    AS 'CBD_CONGESTION_FEE',
        total_amount          AS 'TOTAL_AMOUNT'
    )
)
GROUP BY charge_field
ORDER BY charge_field;