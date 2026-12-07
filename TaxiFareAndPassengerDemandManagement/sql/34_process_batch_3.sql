
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 34_process_batch_3.sql
-- PURPOSE: Clean and process the 100,000 records in Batch 3
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- ============================================================
-- 1. VERIFY BATCH 3 BEFORE PROCESSING
-- ============================================================

SELECT
    b.BATCH_ID,
    b.BATCH_STATUS,
    b.TOTAL_RECORDS,
    b.PROCESSED_RECORDS,
    b.ACCEPTED_RECORDS,
    b.REJECTED_RECORDS,
    COUNT(s.STAGING_ID) AS ACTUAL_STAGED
FROM IMPORT_BATCHES b
LEFT JOIN STG_TAXI_TRIPS s
    ON b.BATCH_ID = s.BATCH_ID
WHERE b.BATCH_ID = 3
GROUP BY
    b.BATCH_ID,
    b.BATCH_STATUS,
    b.TOTAL_RECORDS,
    b.PROCESSED_RECORDS,
    b.ACCEPTED_RECORDS,
    b.REJECTED_RECORDS;


-- ============================================================
-- 2. EXECUTE OUR EXISTING PROCESSING PACKAGE
-- ============================================================

BEGIN

    DBMS_OUTPUT.PUT_LINE(
        'Starting Batch 3 processing...'
    );

    PKG_TAXI_PROCESSING.PROCESS_BATCH(3);

    DBMS_OUTPUT.PUT_LINE(
        'Batch 3 processing procedure completed.'
    );

EXCEPTION

    WHEN OTHERS THEN

        DBMS_OUTPUT.PUT_LINE(
            'BATCH 3 PROCESSING ERROR: ' || SQLERRM
        );

        RAISE;

END;
/


-- ============================================================
-- 3. VERIFY BATCH PROCESSING STATISTICS
-- ============================================================

SELECT
    BATCH_ID,
    BATCH_STATUS,
    TOTAL_RECORDS,
    PROCESSED_RECORDS,
    ACCEPTED_RECORDS,
    REJECTED_RECORDS,
    IMPORT_COMPLETED_AT
FROM IMPORT_BATCHES
WHERE BATCH_ID = 3;


-- ============================================================
-- 4. VERIFY ACTUAL STAGING STATUS COUNTS
-- ============================================================

SELECT
    PROCESS_STATUS,
    COUNT(*) AS TOTAL_RECORDS
FROM STG_TAXI_TRIPS
WHERE BATCH_ID = 3
GROUP BY PROCESS_STATUS
ORDER BY PROCESS_STATUS;


-- ============================================================
-- 5. VERIFY NEW ACCEPTED TRIPS
-- ============================================================

SELECT
    COUNT(*) AS BATCH_3_ACCEPTED_TRIPS
FROM TAXI_TRIPS t
JOIN STG_TAXI_TRIPS s
    ON t.STAGING_ID = s.STAGING_ID
WHERE s.BATCH_ID = 3;


-- ============================================================
-- 6. VERIFY OVERALL DATABASE RECORD COUNTS
-- ============================================================

SELECT
    (SELECT COUNT(*) FROM STG_TAXI_TRIPS)
        AS TOTAL_STAGED,

    (SELECT COUNT(*) FROM TAXI_TRIPS)
        AS TOTAL_ACCEPTED_TRIPS,

    (SELECT COUNT(*)
     FROM STG_TAXI_TRIPS
     WHERE PROCESS_STATUS = 'REJECTED')
        AS TOTAL_REJECTED,

    (SELECT COUNT(*)
     FROM STG_TAXI_TRIPS
     WHERE PROCESS_STATUS = 'PENDING')
        AS TOTAL_PENDING
FROM DUAL;


-- ============================================================
-- 7. CHECK AVAILABLE SCHEMA STORAGE
-- ============================================================

SELECT
    ROUND(SUM(BYTES) / 1024 / 1024, 2)
        AS SCHEMA_SIZE_MB
FROM USER_SEGMENTS;
