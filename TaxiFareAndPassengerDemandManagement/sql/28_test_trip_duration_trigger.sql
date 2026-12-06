
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 28_test_trip_duration_trigger.sql
-- PURPOSE: Verify automatic trip duration calculations
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE

    v_trip_id NUMBER;
    v_original_pickup TIMESTAMP;
    v_original_dropoff TIMESTAMP;
    v_original_duration NUMBER;

    v_duration NUMBER;
    v_error_caught BOOLEAN;
    v_restored NUMBER;

BEGIN

    SAVEPOINT trip_duration_test_start;

    -- ========================================================
    -- TEST 1: SELECT AN EXISTING ACCEPTED TRIP
    -- ========================================================

    SELECT
        TRIP_ID,
        PICKUP_DATETIME,
        DROPOFF_DATETIME,
        TRIP_DURATION_MINUTES
    INTO
        v_trip_id,
        v_original_pickup,
        v_original_dropoff,
        v_original_duration
    FROM (
        SELECT
            TRIP_ID,
            PICKUP_DATETIME,
            DROPOFF_DATETIME,
            TRIP_DURATION_MINUTES
        FROM TAXI_TRIPS
        ORDER BY TRIP_ID
    )
    WHERE ROWNUM = 1;

    DBMS_OUTPUT.PUT_LINE(
        'Test 1: Existing trip selected - PASS'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Trip ID: ' || v_trip_id
    );

    -- ========================================================
    -- TEST 2: AUTOMATICALLY CALCULATE 10 MINUTES
    -- ========================================================

    UPDATE TAXI_TRIPS
    SET DROPOFF_DATETIME =
            v_original_pickup +
            NUMTODSINTERVAL(10, 'MINUTE'),
        TRIP_DURATION_MINUTES = 999
    WHERE TRIP_ID = v_trip_id;

    SELECT TRIP_DURATION_MINUTES
    INTO v_duration
    FROM TAXI_TRIPS
    WHERE TRIP_ID = v_trip_id;

    IF v_duration <> 10 THEN
        RAISE_APPLICATION_ERROR(
            -20971,
            'Test 2 failed: expected 10 minutes.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 2: Duration calculated as 10 minutes - PASS'
    );

    -- ========================================================
    -- TEST 3: VERIFY SECONDS ARE INCLUDED
    -- ========================================================

    UPDATE TAXI_TRIPS
    SET DROPOFF_DATETIME =
            v_original_pickup +
            NUMTODSINTERVAL(90, 'SECOND')
    WHERE TRIP_ID = v_trip_id;

    SELECT TRIP_DURATION_MINUTES
    INTO v_duration
    FROM TAXI_TRIPS
    WHERE TRIP_ID = v_trip_id;

    IF v_duration <> 1.5 THEN
        RAISE_APPLICATION_ERROR(
            -20972,
            'Test 3 failed: expected 1.5 minutes.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 3: 90 seconds calculated as 1.5 minutes - PASS'
    );

    -- ========================================================
    -- TEST 4: VERIFY A DURATION LONGER THAN ONE DAY
    -- ========================================================

    UPDATE TAXI_TRIPS
    SET DROPOFF_DATETIME =
            v_original_pickup +
            NUMTODSINTERVAL(25, 'HOUR')
    WHERE TRIP_ID = v_trip_id;

    SELECT TRIP_DURATION_MINUTES
    INTO v_duration
    FROM TAXI_TRIPS
    WHERE TRIP_ID = v_trip_id;

    IF v_duration <> 1500 THEN
        RAISE_APPLICATION_ERROR(
            -20973,
            'Test 4 failed: expected 1500 minutes.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 4: 25 hours calculated as 1500 minutes - PASS'
    );

    -- ========================================================
    -- TEST 5: PREVENT INCORRECT MANUAL DURATION
    -- ========================================================

    UPDATE TAXI_TRIPS
    SET TRIP_DURATION_MINUTES = 7777
    WHERE TRIP_ID = v_trip_id;

    SELECT TRIP_DURATION_MINUTES
    INTO v_duration
    FROM TAXI_TRIPS
    WHERE TRIP_ID = v_trip_id;

    IF v_duration <> 1500 THEN
        RAISE_APPLICATION_ERROR(
            -20974,
            'Test 5 failed: incorrect duration was retained.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 5: Incorrect manual duration corrected - PASS'
    );

    -- ========================================================
    -- TEST 6: REJECT EQUAL PICKUP AND DROP-OFF TIMES
    -- ========================================================

    v_error_caught := FALSE;

    BEGIN

        UPDATE TAXI_TRIPS
        SET DROPOFF_DATETIME = v_original_pickup
        WHERE TRIP_ID = v_trip_id;

    EXCEPTION

        WHEN OTHERS THEN

            IF SQLCODE = -20051 THEN
                v_error_caught := TRUE;
            ELSE
                RAISE;
            END IF;

    END;

    IF NOT v_error_caught THEN
        RAISE_APPLICATION_ERROR(
            -20975,
            'Test 6 failed: zero-duration trip accepted.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 6: Zero-duration trip rejected - PASS'
    );

    -- ========================================================
    -- TEST 7: REJECT DROP-OFF BEFORE PICKUP
    -- ========================================================

    v_error_caught := FALSE;

    BEGIN

        UPDATE TAXI_TRIPS
        SET DROPOFF_DATETIME =
                v_original_pickup -
                NUMTODSINTERVAL(5, 'MINUTE')
        WHERE TRIP_ID = v_trip_id;

    EXCEPTION

        WHEN OTHERS THEN

            IF SQLCODE = -20051 THEN
                v_error_caught := TRUE;
            ELSE
                RAISE;
            END IF;

    END;

    IF NOT v_error_caught THEN
        RAISE_APPLICATION_ERROR(
            -20976,
            'Test 7 failed: negative-duration trip accepted.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 7: Negative-duration trip rejected - PASS'
    );

    -- ========================================================
    -- TEST 8: ROLLBACK AND VERIFY ORIGINAL RECORD
    -- ========================================================

    ROLLBACK TO trip_duration_test_start;

    SELECT COUNT(*)
    INTO v_restored
    FROM TAXI_TRIPS
    WHERE TRIP_ID = v_trip_id
      AND PICKUP_DATETIME = v_original_pickup
      AND DROPOFF_DATETIME = v_original_dropoff
      AND (
            TRIP_DURATION_MINUTES = v_original_duration
            OR (
                TRIP_DURATION_MINUTES IS NULL
                AND v_original_duration IS NULL
            )
          );

    IF v_restored <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20977,
            'Test 8 failed: original trip not restored.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 8: Original trip restored - PASS'
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'ALL EIGHT TRIP DURATION TESTS PASSED.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'No permanent taxi trip changes were made.'
    );

EXCEPTION

    WHEN OTHERS THEN

        ROLLBACK TO trip_duration_test_start;

        DBMS_OUTPUT.PUT_LINE(
            'TRIP DURATION TEST FAILED: ' || SQLERRM
        );

        RAISE;

END;
/

-- ============================================================
-- VERIFY THE TOTAL NUMBER OF ACCEPTED TRIPS
-- ============================================================

SELECT COUNT(*) AS TOTAL_ACCEPTED_TRIPS
FROM TAXI_TRIPS;
