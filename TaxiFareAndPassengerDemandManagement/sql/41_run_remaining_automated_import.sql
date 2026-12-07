
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 41_run_remaining_automated_import.sql
-- PURPOSE: Process all remaining January 2025 source records
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- 1. Validate the database state and start the controller

DECLARE
    v_total_staged NUMBER;
    v_last_row NUMBER;
    v_pending NUMBER;
    v_unfinished NUMBER;
BEGIN

    SELECT
        COUNT(*),
        NVL(MAX(SOURCE_ROW_NUMBER), 0),
        NVL(SUM(
            CASE WHEN PROCESS_STATUS = 'PENDING'
                 THEN 1 ELSE 0 END
        ), 0)
    INTO
        v_total_staged,
        v_last_row,
        v_pending
    FROM STG_TAXI_TRIPS;

    SELECT COUNT(*)
    INTO v_unfinished
    FROM IMPORT_BATCHES
    WHERE BATCH_STATUS <> 'COMPLETED'
       OR BATCH_STATUS IS NULL;

    IF v_total_staged <> 410000
       OR v_last_row <> 410000
       OR v_pending <> 0
       OR v_unfinished <> 0 THEN

        RAISE_APPLICATION_ERROR(
            -20240,
            'Unexpected starting state. Import cancelled.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Starting full automated import...'
    );

    PRC_IMPORT_ALL_REMAINING(
        p_batch_size  => 100000,
        p_max_batches => 31
    );

END;
/


-- 2. Check the final source-row coverage and statuses

SELECT
    COUNT(*) AS TOTAL_STAGED,
    MIN(SOURCE_ROW_NUMBER) AS FIRST_SOURCE_ROW,
    MAX(SOURCE_ROW_NUMBER) AS LAST_SOURCE_ROW,
    COUNT(DISTINCT SOURCE_ROW_NUMBER)
        AS DISTINCT_SOURCE_ROWS,
    SUM(CASE WHEN PROCESS_STATUS = 'ACCEPTED'
             THEN 1 ELSE 0 END) AS ACCEPTED,
    SUM(CASE WHEN PROCESS_STATUS = 'REJECTED'
             THEN 1 ELSE 0 END) AS REJECTED,
    SUM(CASE WHEN PROCESS_STATUS = 'PENDING'
             THEN 1 ELSE 0 END) AS PENDING
FROM STG_TAXI_TRIPS;


-- 3. Check batch completion

SELECT
    BATCH_STATUS,
    COUNT(*) AS NUMBER_OF_BATCHES,
    SUM(TOTAL_RECORDS) AS TOTAL_RECORDS,
    SUM(PROCESSED_RECORDS) AS PROCESSED_RECORDS
FROM IMPORT_BATCHES
GROUP BY BATCH_STATUS
ORDER BY BATCH_STATUS;


-- 4. Check accepted taxi trips

SELECT
    COUNT(*) AS TOTAL_ACCEPTED_TRIPS
FROM TAXI_TRIPS;


-- 5. Check schema storage

SELECT
    ROUND(SUM(BYTES) / 1024 / 1024, 2)
        AS SCHEMA_SIZE_MB
FROM USER_SEGMENTS;
