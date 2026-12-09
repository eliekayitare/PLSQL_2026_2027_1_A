-- Read-only comparison of protected insights against individual trip records.
SET SERVEROUTPUT ON
DECLARE
    v_cursor SYS_REFCURSOR;
    v_day DATE;
    v_pickups NUMBER;
    v_days NUMBER := 0;
    v_sum NUMBER := 0;
    v_expected NUMBER;
    v_band NUMBER;
    v_label VARCHAR2(100);
    v_trips NUMBER;
    v_miles NUMBER;
    v_fare NUMBER;
    v_bands_total NUMBER := 0;
    v_id NUMBER;
    v_pickup TIMESTAMP;
    v_zone VARCHAR2(200);
    v_distance NUMBER;
    v_duration NUMBER;
    v_top NUMBER;
BEGIN
    pkg_analyst_insights.get_daily_demand(DATE '2025-01-01', DATE '2025-02-01', v_cursor);
    LOOP
        FETCH v_cursor INTO v_day, v_pickups;
        EXIT WHEN v_cursor%NOTFOUND;
        v_days := v_days + 1;
        v_sum := v_sum + v_pickups;
    END LOOP;
    CLOSE v_cursor;
    SELECT COUNT(*) INTO v_expected FROM taxi_trips
    WHERE pickup_datetime >= DATE '2025-01-01' AND pickup_datetime < DATE '2025-02-01';
    IF v_days <> 31 OR v_sum <> v_expected THEN
        RAISE_APPLICATION_ERROR(-20931, 'Daily trend did not match the trip records.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('PASS - 31 daily trend rows total ' || TO_CHAR(v_sum, 'FM9,999,999') || ' trips');

    pkg_analyst_insights.get_distance_fare(DATE '2025-01-01', DATE '2025-02-01', v_cursor);
    LOOP
        FETCH v_cursor INTO v_band, v_label, v_trips, v_miles, v_fare;
        EXIT WHEN v_cursor%NOTFOUND;
        v_bands_total := v_bands_total + v_trips;
    END LOOP;
    CLOSE v_cursor;
    SELECT COUNT(*) INTO v_expected FROM taxi_trips
    WHERE pickup_datetime >= DATE '2025-01-01' AND pickup_datetime < DATE '2025-02-01'
      AND trip_distance IS NOT NULL AND fare_amount IS NOT NULL;
    IF v_bands_total <> v_expected THEN
        RAISE_APPLICATION_ERROR(-20932, 'Fare/distance groups did not match the trip records.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('PASS - Distance bands cover all ' || TO_CHAR(v_bands_total, 'FM9,999,999') || ' eligible trips');

    DBMS_OUTPUT.PUT_LINE('Read-only checks completed.');
END;
/
