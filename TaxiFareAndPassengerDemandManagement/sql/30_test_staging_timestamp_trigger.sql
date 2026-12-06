
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 30_test_staging_timestamp_trigger.sql
-- PURPOSE: Test automatic staging processing timestamps
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_batch_id NUMBER;
    v_source_row NUMBER;
    v_staging_id NUMBER;

    v_processed_at TIMESTAMP;
    v_previous_timestamp TIMESTAMP;

    v_count NUMBER;

BEGIN

    SAVEPOINT staging_trigger_test_start;

    -- ========================================================
    -- TEST 1: CREATE A TEMPORARY PENDING STAGING RECORD
    -- ========================================================

    SELECT MIN(BATCH_ID)
    INTO v_batch_id
    FROM IMPORT_BATCHES;

    IF v_batch_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20960,
            'No import batch exists for testing.'
        );
    END IF;

    SELECT NVL(MAX(SOURCE_ROW_NUMBER), 0) + 100000
    INTO v_source_row
    FROM STG_TAXI_TRIPS
    WHERE BATCH_ID = v_batch_id;

    INSERT INTO STG_TAXI_TRIPS (
        STAGING_ID,
        BATCH_ID,
        SOURCE_ROW_NUMBER,
        RAW_VENDOR_ID,
        PROCESS_STATUS,
        IMPORTED_AT,
        PROCESSED_AT
    )
    VALUES (
        SEQ_STG_TAXI_TRIPS.NEXTVAL,
        v_batch_id,
        v_source_row,
        'TRIGGER_TEST_ONLY',
        'PENDING',
        SYSTIMESTAMP,
        SYSTIMESTAMP
    )
    RETURNING STAGING_ID INTO v_staging_id;

    SELECT PROCESSED_AT
    INTO v_processed_at
    FROM STG_TAXI_TRIPS
    WHERE STAGING_ID = v_staging_id;

    IF v_processed_at IS NOT NULL THEN
        RAISE_APPLICATION_ERROR(
            -20961,
            'Test 1 failed: PENDING record has a timestamp.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 1: PENDING record has no processing time - PASS'
    );

    -- ========================================================
    -- TEST 2: CHANGE PENDING TO ACCEPTED
    -- ========================================================

    UPDATE STG_TAXI_TRIPS
    SET PROCESS_STATUS = 'ACCEPTED'
    WHERE STAGING_ID = v_staging_id;

    SELECT PROCESSED_AT
    INTO v_processed_at
    FROM STG_TAXI_TRIPS
    WHERE STAGING_ID = v_staging_id;

    IF v_processed_at IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20962,
            'Test 2 failed: ACCEPTED timestamp missing.'
        );
    END IF;

    v_previous_timestamp := v_processed_at;

    DBMS_OUTPUT.PUT_LINE(
        'Test 2: ACCEPTED timestamp generated - PASS'
    );

    -- ========================================================
    -- TEST 3: REPEAT THE SAME STATUS
    -- ========================================================

    UPDATE STG_TAXI_TRIPS
    SET PROCESS_STATUS = 'ACCEPTED'
    WHERE STAGING_ID = v_staging_id;

    SELECT PROCESSED_AT
    INTO v_processed_at
    FROM STG_TAXI_TRIPS
    WHERE STAGING_ID = v_staging_id;

    IF v_processed_at <> v_previous_timestamp THEN
        RAISE_APPLICATION_ERROR(
            -20963,
            'Test 3 failed: timestamp changed unnecessarily.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 3: Repeated status preserves timestamp - PASS'
    );

    -- ========================================================
    -- TEST 4: CHANGE ACCEPTED TO REJECTED
    -- ========================================================

    UPDATE STG_TAXI_TRIPS
    SET PROCESS_STATUS = 'REJECTED',
        PROCESSED_AT = TIMESTAMP '2000-01-01 00:00:00'
    WHERE STAGING_ID = v_staging_id;

    SELECT PROCESSED_AT
    INTO v_processed_at
    FROM STG_TAXI_TRIPS
    WHERE STAGING_ID = v_staging_id;

    IF v_processed_at IS NULL
       OR v_processed_at =
           TIMESTAMP '2000-01-01 00:00:00' THEN

        RAISE_APPLICATION_ERROR(
            -20964,
            'Test 4 failed: REJECTED timestamp not updated.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 4: REJECTED timestamp generated - PASS'
    );

    -- ========================================================
    -- TEST 5: RESET RECORD TO PENDING
    -- ========================================================

    UPDATE STG_TAXI_TRIPS
    SET PROCESS_STATUS = 'PENDING',
        PROCESSED_AT = SYSTIMESTAMP
    WHERE STAGING_ID = v_staging_id;

    SELECT PROCESSED_AT
    INTO v_processed_at
    FROM STG_TAXI_TRIPS
    WHERE STAGING_ID = v_staging_id;

    IF v_processed_at IS NOT NULL THEN
        RAISE_APPLICATION_ERROR(
            -20965,
            'Test 5 failed: reset did not clear timestamp.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 5: Reset to PENDING clears timestamp - PASS'
    );

    -- ========================================================
    -- TEST 6: PROCESS THE RECORD AS REJECTED
    -- ========================================================

    UPDATE STG_TAXI_TRIPS
    SET PROCESS_STATUS = 'REJECTED'
    WHERE STAGING_ID = v_staging_id;

    SELECT COUNT(*)
    INTO v_count
    FROM STG_TAXI_TRIPS
    WHERE STAGING_ID = v_staging_id
      AND PROCESS_STATUS = 'REJECTED'
      AND PROCESSED_AT IS NOT NULL;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20966,
            'Test 6 failed: REJECTED timestamp missing.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 6: PENDING to REJECTED recorded - PASS'
    );

    -- ========================================================
    -- TEST 7: ROLLBACK ALL TEMPORARY CHANGES
    -- ========================================================

    ROLLBACK TO staging_trigger_test_start;

    SELECT COUNT(*)
    INTO v_count
    FROM STG_TAXI_TRIPS
    WHERE STAGING_ID = v_staging_id;

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20967,
            'Test 7 failed: temporary record not removed.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 7: Temporary staging record removed - PASS'
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'ALL SEVEN STAGING TIMESTAMP TESTS PASSED.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'No permanent staging records were added.'
    );

EXCEPTION

    WHEN OTHERS THEN

        ROLLBACK TO staging_trigger_test_start;

        DBMS_OUTPUT.PUT_LINE(
            'STAGING TRIGGER TEST FAILED: ' || SQLERRM
        );

        RAISE;

END;
/

-- ============================================================
-- VERIFY CLEANUP AND DATASET COUNTS
-- ============================================================

SELECT COUNT(*) AS REMAINING_TEST_ROWS
FROM STG_TAXI_TRIPS
WHERE RAW_VENDOR_ID = 'TRIGGER_TEST_ONLY';

SELECT
    PROCESS_STATUS,
    COUNT(*) AS TOTAL_RECORDS
FROM STG_TAXI_TRIPS
GROUP BY PROCESS_STATUS
ORDER BY PROCESS_STATUS;

SELECT COUNT(*) AS TOTAL_ACCEPTED_TRIPS
FROM TAXI_TRIPS;
