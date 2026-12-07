
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 38_test_automated_batch_import.sql
-- PURPOSE: Test one automated 100,000-record import
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- 1. Run the automated batch import

BEGIN
    PRC_IMPORT_NEXT_TAXI_BATCH(100000);
END;
/


-- 2. Verify the latest batch

SELECT
    BATCH_ID,
    BATCH_STATUS,
    TOTAL_RECORDS,
    PROCESSED_RECORDS,
    ACCEPTED_RECORDS,
    REJECTED_RECORDS
FROM IMPORT_BATCHES
WHERE BATCH_ID = (
    SELECT MAX(BATCH_ID)
    FROM IMPORT_BATCHES
);


-- 3. Verify imported source rows

SELECT
    BATCH_ID,
    COUNT(*) AS STAGED_RECORDS,
    MIN(SOURCE_ROW_NUMBER) AS FIRST_SOURCE_ROW,
    MAX(SOURCE_ROW_NUMBER) AS LAST_SOURCE_ROW
FROM STG_TAXI_TRIPS
WHERE SOURCE_ROW_NUMBER BETWEEN 110001 AND 210000
GROUP BY BATCH_ID;


-- 4. Verify overall database totals

SELECT
    COUNT(*) AS TOTAL_STAGED,
    SUM(
        CASE
            WHEN PROCESS_STATUS = 'ACCEPTED'
            THEN 1 ELSE 0
        END
    ) AS ACCEPTED,
    SUM(
        CASE
            WHEN PROCESS_STATUS = 'REJECTED'
            THEN 1 ELSE 0
        END
    ) AS REJECTED,
    SUM(
        CASE
            WHEN PROCESS_STATUS = 'PENDING'
            THEN 1 ELSE 0
        END
    ) AS PENDING
FROM STG_TAXI_TRIPS;


-- 5. Verify schema storage

SELECT
    ROUND(SUM(BYTES) / 1024 / 1024, 2)
        AS SCHEMA_SIZE_MB
FROM USER_SEGMENTS;
