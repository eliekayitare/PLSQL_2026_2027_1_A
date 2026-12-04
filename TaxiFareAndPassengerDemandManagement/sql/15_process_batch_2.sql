
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 15_process_batch_2.sql
-- PURPOSE: Clean Batch 2 and verify processing results
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 1. PROCESS BATCH 2
-- ============================================================

BEGIN
    PRC_CLEAN_TAXI_BATCH(2);
END;
/

-- ============================================================
-- 2. VERIFY STAGING RECORD STATUSES
-- ============================================================

SELECT
    BATCH_ID,
    PROCESS_STATUS,
    COUNT(*) AS TOTAL_RECORDS
FROM STG_TAXI_TRIPS
WHERE BATCH_ID = 2
GROUP BY BATCH_ID, PROCESS_STATUS
ORDER BY PROCESS_STATUS;


-- ============================================================
-- 3. VERIFY IMPORT BATCH STATISTICS
-- ============================================================

SELECT
    BATCH_ID,
    TOTAL_RECORDS,
    PROCESSED_RECORDS,
    ACCEPTED_RECORDS,
    REJECTED_RECORDS,
    BATCH_STATUS
FROM IMPORT_BATCHES
ORDER BY BATCH_ID;


-- ============================================================
-- 4. ANALYZE REJECTION REASONS FOR BATCH 2
-- ============================================================

SELECT
    r.ERROR_CODE,
    COUNT(*) AS REASONS_LOGGED,
    COUNT(DISTINCT r.STAGING_ID) AS AFFECTED_RECORDS
FROM DATA_REJECTION_LOG r
JOIN STG_TAXI_TRIPS s
    ON r.STAGING_ID = s.STAGING_ID
WHERE s.BATCH_ID = 2
GROUP BY r.ERROR_CODE
ORDER BY REASONS_LOGGED DESC;


-- ============================================================
-- 5. VERIFY ALL ACCEPTED TAXI TRIPS
-- ============================================================

SELECT
    s.BATCH_ID,
    COUNT(*) AS ACCEPTED_TRIPS
FROM TAXI_TRIPS t
JOIN STG_TAXI_TRIPS s
    ON t.STAGING_ID = s.STAGING_ID
GROUP BY s.BATCH_ID
ORDER BY s.BATCH_ID;


-- ============================================================
-- 6. VERIFY OVERALL DATASET TOTALS
-- ============================================================

SELECT
    (SELECT COUNT(*) FROM STG_TAXI_TRIPS)
        AS TOTAL_STAGED,

    (SELECT COUNT(*) FROM TAXI_TRIPS)
        AS TOTAL_ACCEPTED,

    (SELECT COUNT(*)
     FROM STG_TAXI_TRIPS
     WHERE PROCESS_STATUS = 'REJECTED')
        AS TOTAL_REJECTED,

    (SELECT COUNT(*)
     FROM STG_TAXI_TRIPS
     WHERE PROCESS_STATUS = 'PENDING')
        AS TOTAL_PENDING
FROM DUAL;
