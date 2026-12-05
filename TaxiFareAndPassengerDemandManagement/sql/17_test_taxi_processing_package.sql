
-- ============================================================
-- TEST SCRIPT: 17_test_taxi_processing_package.sql
-- PURPOSE: Test package functions and custom exceptions
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE

    v_duration NUMBER;

BEGIN

    -- Test 1: Trip duration calculation

    v_duration :=
        PKG_TAXI_PROCESSING.CALCULATE_TRIP_DURATION(
            TIMESTAMP '2025-01-01 10:00:00',
            TIMESTAMP '2025-01-01 10:30:00'
        );

    DBMS_OUTPUT.PUT_LINE(
        'Test 1 - Trip duration: ' || v_duration || ' minutes'
    );


    -- Test 2: Store-and-forward validation

    DBMS_OUTPUT.PUT_LINE(
        'Test 2 - Flag Y: ' ||
        PKG_TAXI_PROCESSING.IS_VALID_STORE_FLAG('Y')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 3 - Flag N: ' ||
        PKG_TAXI_PROCESSING.IS_VALID_STORE_FLAG('N')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 4 - Invalid flag X: ' ||
        PKG_TAXI_PROCESSING.IS_VALID_STORE_FLAG('X')
    );


    -- Test 3: Passenger count validation

    DBMS_OUTPUT.PUT_LINE(
        'Test 5 - Passenger count 4: ' ||
        PKG_TAXI_PROCESSING.IS_VALID_PASSENGER_COUNT(4)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 6 - Passenger count -2: ' ||
        PKG_TAXI_PROCESSING.IS_VALID_PASSENGER_COUNT(-2)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 7 - Passenger count 0: ' ||
        PKG_TAXI_PROCESSING.IS_VALID_PASSENGER_COUNT(0)
    );


    -- Test 4: Custom exception

    BEGIN

        v_duration :=
            PKG_TAXI_PROCESSING.CALCULATE_TRIP_DURATION(
                TIMESTAMP '2025-01-01 11:00:00',
                TIMESTAMP '2025-01-01 10:00:00'
            );

    EXCEPTION
        WHEN PKG_TAXI_PROCESSING.e_invalid_trip_time THEN

            DBMS_OUTPUT.PUT_LINE(
                'Test 8 - Custom exception verified: '
                || SQLERRM
            );

    END;

    DBMS_OUTPUT.PUT_LINE(
        'PACKAGE TESTING COMPLETED.'
    );

END;
/
