
-- ============================================================
-- SCRIPT: 19_test_taxi_analytics_package.sql
-- PURPOSE: Test taxi analytics functions and procedure
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE

    v_total_trips NUMBER;
    v_total_revenue NUMBER;
    v_average_fare NUMBER;
    v_average_distance NUMBER;

    v_results SYS_REFCURSOR;

    v_location_id TAXI_ZONES.LOCATION_ID%TYPE;
    v_borough TAXI_ZONES.BOROUGH%TYPE;
    v_zone_name TAXI_ZONES.ZONE_NAME%TYPE;
    v_trip_count NUMBER;

BEGIN

    -- Test 1: Total taxi trips

    v_total_trips :=
        PKG_TAXI_ANALYTICS.GET_TOTAL_TRIPS();

    DBMS_OUTPUT.PUT_LINE(
        'Total taxi trips: ' || v_total_trips
    );


    -- Test 2: Total recorded revenue

    v_total_revenue :=
        PKG_TAXI_ANALYTICS.GET_TOTAL_REVENUE();

    DBMS_OUTPUT.PUT_LINE(
        'Total recorded revenue: ' || v_total_revenue
    );


    -- Test 3: Average fare

    v_average_fare :=
        PKG_TAXI_ANALYTICS.GET_AVERAGE_FARE();

    DBMS_OUTPUT.PUT_LINE(
        'Average taxi fare: ' || v_average_fare
    );


    -- Test 4: Average trip distance

    v_average_distance :=
        PKG_TAXI_ANALYTICS.GET_AVERAGE_DISTANCE();

    DBMS_OUTPUT.PUT_LINE(
        'Average trip distance: ' || v_average_distance
    );


    -- Test 5: Busiest pickup locations

    DBMS_OUTPUT.PUT_LINE(
        'TOP 10 BUSIEST PICKUP LOCATIONS'
    );

    DBMS_OUTPUT.PUT_LINE(
        '-------------------------------'
    );

    PKG_TAXI_ANALYTICS.GET_TOP_PICKUP_ZONES(
        10,
        v_results
    );

    LOOP

        FETCH v_results
        INTO
            v_location_id,
            v_borough,
            v_zone_name,
            v_trip_count;

        EXIT WHEN v_results%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(
            v_zone_name || ' (' || v_borough ||
            ') - ' || v_trip_count || ' trips'
        );

    END LOOP;

    CLOSE v_results;


    -- Test 6: Invalid result limit

    BEGIN

        PKG_TAXI_ANALYTICS.GET_TOP_PICKUP_ZONES(
            25,
            v_results
        );

    EXCEPTION
        WHEN OTHERS THEN

            DBMS_OUTPUT.PUT_LINE(
                'Invalid limit test: ' || SQLERRM
            );

    END;


    DBMS_OUTPUT.PUT_LINE(
        'ANALYTICS PACKAGE TESTING COMPLETED.'
    );

END;
/
