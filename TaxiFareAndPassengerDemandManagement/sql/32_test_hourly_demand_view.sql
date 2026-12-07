
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 32_test_hourly_demand_view.sql
-- PURPOSE: Verify hourly demand analytics
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE

    v_hour_count NUMBER;
    v_distinct_hours NUMBER;

    v_source_trips NUMBER;
    v_hourly_trips NUMBER;

    v_source_revenue NUMBER;
    v_hourly_revenue NUMBER;

    v_min_hour NUMBER;
    v_max_hour NUMBER;

    v_peak_hour VARCHAR2(10);
    v_peak_trips NUMBER;

    v_invalid_rows NUMBER;

BEGIN

    -- ========================================================
    -- TEST 1: VERIFY ALL 24 HOURS EXIST
    -- ========================================================

    SELECT
        COUNT(*),
        COUNT(DISTINCT HOUR_OF_DAY)
    INTO
        v_hour_count,
        v_distinct_hours
    FROM VW_ANALYTICS_HOURLY_PICKUPS;

    IF v_hour_count <> 24
       OR v_distinct_hours <> 24 THEN

        RAISE_APPLICATION_ERROR(
            -20950,
            'Hourly view must contain 24 unique hours.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 1: All 24 hours available - PASS'
    );


    -- ========================================================
    -- TEST 2: VERIFY HOUR RANGE
    -- ========================================================

    SELECT
        MIN(HOUR_OF_DAY),
        MAX(HOUR_OF_DAY)
    INTO
        v_min_hour,
        v_max_hour
    FROM VW_ANALYTICS_HOURLY_PICKUPS;

    IF v_min_hour <> 0 OR v_max_hour <> 23 THEN

        RAISE_APPLICATION_ERROR(
            -20951,
            'Incorrect hourly range.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 2: Hour range 00 to 23 - PASS'
    );


    -- ========================================================
    -- TEST 3: COMPARE TRIP COUNTS
    -- ========================================================

    SELECT COUNT(*)
    INTO v_source_trips
    FROM TAXI_TRIPS;

    SELECT SUM(TOTAL_TRIPS)
    INTO v_hourly_trips
    FROM VW_ANALYTICS_HOURLY_PICKUPS;

    IF v_source_trips <> v_hourly_trips THEN

        RAISE_APPLICATION_ERROR(
            -20952,
            'Hourly trip counts do not match source data.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 3: Trip counts match - PASS'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total accepted trips: ' || v_source_trips
    );


    -- ========================================================
    -- TEST 4: COMPARE RECORDED REVENUE
    -- ========================================================

    SELECT ROUND(NVL(SUM(TOTAL_AMOUNT), 0), 2)
    INTO v_source_revenue
    FROM TAXI_TRIPS;

    SELECT ROUND(NVL(SUM(RECORDED_REVENUE), 0), 2)
    INTO v_hourly_revenue
    FROM VW_ANALYTICS_HOURLY_PICKUPS;

    IF ABS(v_source_revenue - v_hourly_revenue) > 0.01
    THEN

        RAISE_APPLICATION_ERROR(
            -20953,
            'Hourly revenue does not match source data.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 4: Recorded revenue totals match - PASS'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total recorded revenue: ' || v_source_revenue
    );


    -- ========================================================
    -- TEST 5: IDENTIFY THE BUSIEST HOUR
    -- ========================================================

    SELECT
        HOUR_LABEL,
        TOTAL_TRIPS
    INTO
        v_peak_hour,
        v_peak_trips
    FROM (

        SELECT
            HOUR_LABEL,
            TOTAL_TRIPS
        FROM VW_ANALYTICS_HOURLY_PICKUPS
        ORDER BY TOTAL_TRIPS DESC, HOUR_OF_DAY

    )
    WHERE ROWNUM = 1;

    IF v_peak_trips <= 0 THEN

        RAISE_APPLICATION_ERROR(
            -20954,
            'Peak hour calculation is invalid.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 5: Busiest hour identified - PASS'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Peak hour: ' || v_peak_hour
    );

    DBMS_OUTPUT.PUT_LINE(
        'Trips during peak hour: ' || v_peak_trips
    );


    -- ========================================================
    -- TEST 6: CHECK FOR INVALID HOURLY RECORDS
    -- ========================================================

    SELECT COUNT(*)
    INTO v_invalid_rows
    FROM VW_ANALYTICS_HOURLY_PICKUPS
    WHERE HOUR_OF_DAY IS NULL
       OR TOTAL_TRIPS IS NULL
       OR TOTAL_TRIPS < 0;

    IF v_invalid_rows > 0 THEN

        RAISE_APPLICATION_ERROR(
            -20955,
            'Invalid hourly analytics records detected.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 6: No invalid hourly records - PASS'
    );


    -- ========================================================
    -- FINAL VERIFICATION
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'ALL SIX HOURLY ANALYTICS TESTS PASSED.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'The dataset was not modified.'
    );

EXCEPTION

    WHEN OTHERS THEN

        DBMS_OUTPUT.PUT_LINE(
            'HOURLY ANALYTICS TEST FAILED: ' || SQLERRM
        );

        RAISE;

END;
/

-- ============================================================
-- DISPLAY THE FIVE BUSIEST HOURS
-- ============================================================

SELECT
    HOUR_LABEL,
    TOTAL_TRIPS,
    AVERAGE_FARE,
    RECORDED_REVENUE
FROM VW_ANALYTICS_HOURLY_PICKUPS
ORDER BY TOTAL_TRIPS DESC, HOUR_OF_DAY
FETCH FIRST 5 ROWS ONLY;
