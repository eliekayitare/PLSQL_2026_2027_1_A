-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 36_verify_numbered_source_alignment.sql
-- PURPOSE: Verify that the numbered source matches
--          the 110,000 previously staged records.
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 1. COMPARE EXISTING AND NUMBERED SOURCE RECORDS
-- ============================================================

WITH existing_records AS (
    SELECT *
    FROM STG_TAXI_TRIPS
    WHERE SOURCE_ROW_NUMBER BETWEEN 1 AND 110000
),
numbered_records AS (
    SELECT *
    FROM TAXI_TRIPS_NUMBERED_EXT
    WHERE SOURCE_ROW_NUMBER BETWEEN 1 AND 110000
)
SELECT
    COUNT(*) AS ROWS_CHECKED,

    -- Check records missing from staging
    SUM(
        CASE
            WHEN s.STAGING_ID IS NULL THEN 1
            ELSE 0
        END
    ) AS MISSING_IN_STAGING,

    -- Check records missing from numbered source
    SUM(
        CASE
            WHEN e.SOURCE_ROW_NUMBER IS NULL THEN 1
            ELSE 0
        END
    ) AS MISSING_IN_SOURCE,

    -- Compare all 20 original taxi data fields
    SUM(
        CASE
            WHEN s.STAGING_ID IS NOT NULL
             AND e.SOURCE_ROW_NUMBER IS NOT NULL
             AND (
                 DECODE(s.RAW_VENDOR_ID,
                        e.VENDORID, 0, 1) = 1

              OR DECODE(s.RAW_PICKUP_DATETIME,
                        e.TPEP_PICKUP_DATETIME, 0, 1) = 1

              OR DECODE(s.RAW_DROPOFF_DATETIME,
                        e.TPEP_DROPOFF_DATETIME, 0, 1) = 1

              OR DECODE(s.RAW_PASSENGER_COUNT,
                        e.PASSENGER_COUNT, 0, 1) = 1

              OR DECODE(s.RAW_TRIP_DISTANCE,
                        e.TRIP_DISTANCE, 0, 1) = 1

              OR DECODE(s.RAW_RATECODE_ID,
                        e.RATECODEID, 0, 1) = 1

              OR DECODE(s.RAW_STORE_AND_FWD_FLAG,
                        e.STORE_AND_FWD_FLAG, 0, 1) = 1

              OR DECODE(s.RAW_PULOCATIONID,
                        e.PULOCATIONID, 0, 1) = 1

              OR DECODE(s.RAW_DOLOCATIONID,
                        e.DOLOCATIONID, 0, 1) = 1

              OR DECODE(s.RAW_PAYMENT_TYPE,
                        e.PAYMENT_TYPE, 0, 1) = 1

              OR DECODE(s.RAW_FARE_AMOUNT,
                        e.FARE_AMOUNT, 0, 1) = 1

              OR DECODE(s.RAW_EXTRA,
                        e.EXTRA, 0, 1) = 1

              OR DECODE(s.RAW_MTA_TAX,
                        e.MTA_TAX, 0, 1) = 1

              OR DECODE(s.RAW_TIP_AMOUNT,
                        e.TIP_AMOUNT, 0, 1) = 1

              OR DECODE(s.RAW_TOLLS_AMOUNT,
                        e.TOLLS_AMOUNT, 0, 1) = 1

              OR DECODE(s.RAW_IMPROVEMENT_SURCHARGE,
                        e.IMPROVEMENT_SURCHARGE, 0, 1) = 1

              OR DECODE(s.RAW_TOTAL_AMOUNT,
                        e.TOTAL_AMOUNT, 0, 1) = 1

              OR DECODE(s.RAW_CONGESTION_SURCHARGE,
                        e.CONGESTION_SURCHARGE, 0, 1) = 1

              OR DECODE(s.RAW_AIRPORT_FEE,
                        e.AIRPORT_FEE, 0, 1) = 1

              OR DECODE(s.RAW_CBD_CONGESTION_FEE,
                        e.CBD_CONGESTION_FEE, 0, 1) = 1
             )
            THEN 1
            ELSE 0
        END
    ) AS MISMATCHED_RECORDS

FROM existing_records s
FULL OUTER JOIN numbered_records e
    ON s.SOURCE_ROW_NUMBER = e.SOURCE_ROW_NUMBER;