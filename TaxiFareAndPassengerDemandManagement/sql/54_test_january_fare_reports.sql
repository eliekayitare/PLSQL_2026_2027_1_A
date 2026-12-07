-- ============================================================
-- SCRIPT: 54_test_january_fare_reports.sql
-- PURPOSE: Verify both January 2025 fare reports
-- ============================================================

SET SERVEROUTPUT ON

DECLARE
    c_start_day CONSTANT DATE := DATE '2025-01-01';
    c_end_day   CONSTANT DATE := DATE '2025-02-01';

    -- Independent reference query using individual trips.
    CURSOR c_expected_zones IS
        SELECT
            z.location_id,
            z.borough,
            z.zone_name,
            COUNT(*) AS pickup_trips,
            ROUND(AVG(t.fare_amount), 2) AS avg_fare_usd,
            SUM(t.fare_amount) AS zone_fare_usd,
            SUM(SUM(t.fare_amount)) OVER () AS all_zones_fare_usd
        FROM taxi_trips t
        JOIN taxi_zones z
            ON z.location_id = t.pu_location_id
        WHERE t.pickup_datetime >= c_start_day
          AND t.pickup_datetime <  c_end_day
        GROUP BY z.location_id, z.borough, z.zone_name
        ORDER BY zone_fare_usd DESC NULLS LAST, z.location_id
        FETCH FIRST 10 ROWS ONLY;

    v_results      SYS_REFCURSOR;
    v_zone         c_expected_zones%ROWTYPE;
    v_rank         NUMBER := 0;
    v_trips        NUMBER;
    v_avg_fare     NUMBER;
    v_avg_distance NUMBER;
    v_total_fare   NUMBER;

BEGIN
    -- Test 1: Compare the fare and distance summary with Step 28.8.
    PKG_TAXI_PERIOD_REPORTS.GET_FARE_DISTANCE_SUMMARY(
        p_start_day => c_start_day,
        p_end_day   => c_end_day,
        p_results   => v_results
    );

    FETCH v_results INTO v_trips, v_avg_fare, v_avg_distance, v_total_fare;

    IF v_results%NOTFOUND
       OR NVL(v_trips, -1)        <> 3253288
       OR NVL(v_avg_fare, -1)     <> 18.22
       OR NVL(v_avg_distance, -1) <> 5.51
       OR NVL(v_total_fare, -1)   <> 59272730.71 THEN
        RAISE_APPLICATION_ERROR(-20971, 'January fare summary differs from Step 28.8.');
    END IF;

    FETCH v_results INTO v_trips, v_avg_fare, v_avg_distance, v_total_fare;
    IF v_results%FOUND THEN
        RAISE_APPLICATION_ERROR(-20972, 'Expected exactly one fare summary row.');
    END IF;
    CLOSE v_results;

    DBMS_OUTPUT.PUT_LINE(
        'PASS: January summary matches: 3,253,288 trips, ' ||
        '$18.22 average fare, 5.51 average miles, $59,272,730.71 total fare.'
    );

    -- Test 2: Compare each package row with the independent ranking.
    PKG_TAXI_PERIOD_REPORTS.GET_TOP_FARE_ZONES(
        p_start_day => c_start_day,
        p_end_day   => c_end_day,
        p_results   => v_results
    );

    DBMS_OUTPUT.PUT_LINE('JANUARY 2025 - TOP 10 PICKUP ZONES BY RECORDED FARE');

    FOR expected IN c_expected_zones LOOP
        v_rank := v_rank + 1;
        FETCH v_results INTO v_zone;

        IF v_results%NOTFOUND THEN
            RAISE_APPLICATION_ERROR(-20973, 'Missing package row at rank ' || v_rank);
        END IF;

        IF NVL(v_zone.location_id, -1)        <> expected.location_id
           OR NVL(v_zone.borough, '?')        <> NVL(expected.borough, '?')
           OR NVL(v_zone.zone_name, '?')      <> expected.zone_name
           OR NVL(v_zone.pickup_trips, -1)    <> expected.pickup_trips
           OR NVL(v_zone.avg_fare_usd, -1)    <> expected.avg_fare_usd
           OR NVL(v_zone.zone_fare_usd, -1)   <> expected.zone_fare_usd
           OR NVL(v_zone.all_zones_fare_usd, -1) <> expected.all_zones_fare_usd THEN
            RAISE_APPLICATION_ERROR(
                -20974, 'Fare ranking differs at rank ' || v_rank ||
                        '. Expected zone: ' || expected.zone_name
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            v_rank || '. ' || v_zone.zone_name ||
            ' | Pickups: ' || TO_CHAR(v_zone.pickup_trips, 'FM9,999,999') ||
            ' | Average fare: $' || TO_CHAR(v_zone.avg_fare_usd, 'FM9,990.00') ||
            ' | Total fare: $' || TO_CHAR(v_zone.zone_fare_usd, 'FM999,999,990.00')
        );
    END LOOP;

    FETCH v_results INTO v_zone;
    IF v_results%FOUND OR v_rank <> 10 THEN
        RAISE_APPLICATION_ERROR(-20975, 'Expected exactly 10 ranked zones.');
    END IF;
    CLOSE v_results;

    DBMS_OUTPUT.PUT_LINE('PASS: All 10 fare zones match the independent SQL query.');
END;
/