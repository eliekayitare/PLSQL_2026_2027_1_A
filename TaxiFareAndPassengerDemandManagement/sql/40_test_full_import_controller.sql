
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 40_test_full_import_controller.sql
-- PURPOSE: Test one automated import controller step
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- 1. Verify that no unfinished batches exist

SELECT
    BATCH_ID,
    BATCH_STATUS,
    TOTAL_RECORDS,
    PROCESSED_RECORDS
FROM IMPORT_BATCHES
WHERE BATCH_STATUS <> 'COMPLETED';


-- 2. Execute the controller for ONE batch only

BEGIN
    PRC_IMPORT_ALL_REMAINING(
        p_batch_size  => 100000,
        p_max_batches => 1
    );
END;
/


-- 3. Verify the latest import batch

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


-- 4. Verify the newly imported source range

SELECT
    BATCH_ID,
    COUNT(*) AS TOTAL_STAGED,
    MIN(SOURCE_ROW_NUMBER) AS FIRST_SOURCE_ROW,
    MAX(SOURCE_ROW_NUMBER) AS LAST_SOURCE_ROW
FROM STG_TAXI_TRIPS
WHERE SOURCE_ROW_NUMBER BETWEEN 210001 AND 310000
GROUP BY BATCH_ID;


-- 5. Verify overall database totals

SELECT
    COUNT(*) AS TOTAL_STAGED,
    SUM(CASE
        WHEN PROCESS_STATUS = 'ACCEPTED'
        THEN 1 ELSE 0
    END) AS ACCEPTED,
    SUM(CASE
        WHEN PROCESS_STATUS = 'REJECTED'
        THEN 1 ELSE 0
    END) AS REJECTED,
    SUM(CASE
        WHEN PROCESS_STATUS = 'PENDING'
        THEN 1 ELSE 0
    END) AS PENDING
FROM STG_TAXI_TRIPS;


-- 6. Verify schema storage

SELECT
    ROUND(SUM(BYTES) / 1024 / 1024, 2)
        AS SCHEMA_SIZE_MB
FROM USER_SEGMENTS;
