-- Step 29.8: Flag unusual charges using the limits from script 60.

CREATE OR REPLACE FUNCTION FN_CHARGE_REVIEW_REASON (
    p_charge_field IN VARCHAR2,
    p_amount_usd   IN NUMBER
)
RETURN VARCHAR2 DETERMINISTIC
IS
    PRAGMA UDF;
    v_limit NUMBER;
BEGIN
    -- Fixed review limits from the positive-amount 99.9th percentiles.
    v_limit := CASE UPPER(TRIM(p_charge_field))
        WHEN 'AIRPORT_FEE'           THEN 1.75
        WHEN 'CBD_CONGESTION_FEE'    THEN 0.75
        WHEN 'CONGESTION_SURCHARGE'  THEN 2.50
        WHEN 'EXTRA'                 THEN 11.75
        WHEN 'FARE_AMOUNT'           THEN 128.30
        WHEN 'IMPROVEMENT_SURCHARGE' THEN 1.00
        WHEN 'MTA_TAX'               THEN 0.50
        WHEN 'TIP_AMOUNT'            THEN 30.00
        WHEN 'TOLLS_AMOUNT'          THEN 34.94
        WHEN 'TOTAL_AMOUNT'          THEN 161.85
    END;

    IF v_limit IS NULL THEN
        RAISE_APPLICATION_ERROR(-20064, 'Unrecognized taxi charge field.');
    END IF;

    IF p_amount_usd < 0 THEN
        RETURN 'NEGATIVE_AMOUNT';
    ELSIF p_amount_usd > v_limit THEN
        RETURN 'ABOVE_REVIEW_LIMIT';
    END IF;

    RETURN NULL;
END FN_CHARGE_REVIEW_REASON;
/

CREATE OR REPLACE VIEW VW_TRIP_CHARGE_REVIEW AS
SELECT
    trip_id,
    staging_id,
    pickup_datetime,
    charge_field,
    amount_usd,
    review_reason
FROM (
    SELECT
        trip_id,
        staging_id,
        pickup_datetime,
        charge_field,
        amount_usd,
        CAST(
            FN_CHARGE_REVIEW_REASON(charge_field, amount_usd)
            AS VARCHAR2(20)
        ) AS review_reason
    FROM taxi_trips
    UNPIVOT (
        amount_usd FOR charge_field IN (
            airport_fee           AS 'AIRPORT_FEE',
            cbd_congestion_fee    AS 'CBD_CONGESTION_FEE',
            congestion_surcharge  AS 'CONGESTION_SURCHARGE',
            extra                 AS 'EXTRA',
            fare_amount           AS 'FARE_AMOUNT',
            improvement_surcharge AS 'IMPROVEMENT_SURCHARGE',
            mta_tax               AS 'MTA_TAX',
            tip_amount            AS 'TIP_AMOUNT',
            tolls_amount          AS 'TOLLS_AMOUNT',
            total_amount          AS 'TOTAL_AMOUNT'
        )
    )
    WHERE amount_usd <> 0
)
WHERE review_reason IS NOT NULL
WITH READ ONLY;

-- Test 1: Check the exact boundary, a negative amount, zero and missing data.
PROMPT TEST 1 - CHARGE RULE BOUNDARIES

SELECT CASE
    WHEN FN_CHARGE_REVIEW_REASON('FARE_AMOUNT', 128.30) IS NULL
     AND FN_CHARGE_REVIEW_REASON('FARE_AMOUNT', 128.31) = 'ABOVE_REVIEW_LIMIT'
     AND FN_CHARGE_REVIEW_REASON('TOTAL_AMOUNT', -7.75) = 'NEGATIVE_AMOUNT'
     AND FN_CHARGE_REVIEW_REASON('TIP_AMOUNT', 0) IS NULL
     AND FN_CHARGE_REVIEW_REASON('AIRPORT_FEE', NULL) IS NULL
    THEN 'PASS'
    ELSE 'FAIL'
END AS boundary_test
FROM dual;

-- Test 2: Check the specific charges traced to staging in script 59.
PROMPT TEST 2 - VERIFIED SOURCE EXAMPLES

SET LINESIZE 150
COLUMN charge_field  FORMAT A16
COLUMN amount_usd    FORMAT 999,999,990.00
COLUMN review_reason FORMAT A20

SELECT trip_id, staging_id, charge_field, amount_usd, review_reason
FROM vw_trip_charge_review
WHERE (trip_id = 1833525 AND charge_field IN ('FARE_AMOUNT', 'TOTAL_AMOUNT'))
   OR (trip_id = 2470823 AND charge_field = 'TOTAL_AMOUNT')
ORDER BY trip_id, charge_field;