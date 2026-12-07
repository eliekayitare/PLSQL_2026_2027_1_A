-- Step 29.7: Find candidate review limits for positive trip charges
SET LINESIZE 150
SET PAGESIZE 100

COLUMN charge_field   FORMAT A24
COLUMN positive_rows  FORMAT 9,999,999
COLUMN p99_usd        FORMAT 999,999,990.00
COLUMN p999_usd       FORMAT 999,999,990.00
COLUMN max_usd        FORMAT 999,999,990.00

SELECT
    charge_field,
    COUNT(*) AS positive_rows,
    PERCENTILE_DISC(0.99) WITHIN GROUP
        (ORDER BY amount_usd) AS p99_usd,
    PERCENTILE_DISC(0.999) WITHIN GROUP
        (ORDER BY amount_usd) AS p999_usd,
    MAX(amount_usd) AS max_usd
FROM taxi_trips
UNPIVOT (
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
WHERE amount_usd > 0
GROUP BY charge_field
ORDER BY charge_field;