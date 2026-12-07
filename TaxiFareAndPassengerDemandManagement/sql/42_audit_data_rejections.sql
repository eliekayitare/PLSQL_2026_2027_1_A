
-- =====================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 42_audit_data_rejections.sql
-- PURPOSE: Investigate rejected taxi records
-- =====================================================

-- 1. Compare rejection rates across recent batches

SELECT
    BATCH_ID,
    TOTAL_RECORDS,
    ACCEPTED_RECORDS,
    REJECTED_RECORDS,
    ROUND(
        REJECTED_RECORDS * 100 /
        NULLIF(TOTAL_RECORDS, 0),
        2
    ) AS REJECTION_PERCENT
FROM IMPORT_BATCHES
WHERE BATCH_ID BETWEEN 30 AND 37
ORDER BY BATCH_ID;


-- 2. Investigate where rejections occur
--    within the final batch

SELECT
    FLOOR(
        (SOURCE_ROW_NUMBER - 3410001) / 10000
    ) + 1 AS SEGMENT_NUMBER,

    MIN(SOURCE_ROW_NUMBER) AS FIRST_ROW,
    MAX(SOURCE_ROW_NUMBER) AS LAST_ROW,

    COUNT(*) AS TOTAL_RECORDS,

    SUM(
        CASE WHEN PROCESS_STATUS = 'ACCEPTED'
        THEN 1 ELSE 0 END
    ) AS ACCEPTED,

    SUM(
        CASE WHEN PROCESS_STATUS = 'REJECTED'
        THEN 1 ELSE 0 END
    ) AS REJECTED

FROM STG_TAXI_TRIPS
WHERE BATCH_ID = 37

GROUP BY
    FLOOR(
        (SOURCE_ROW_NUMBER - 3410001) / 10000
    ) + 1

ORDER BY SEGMENT_NUMBER;


-- 3. Inspect the rejection log table structure
--    before querying rejection reasons

SELECT
    COLUMN_NAME,
    DATA_TYPE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'DATA_REJECTION_LOG'
ORDER BY COLUMN_ID;
