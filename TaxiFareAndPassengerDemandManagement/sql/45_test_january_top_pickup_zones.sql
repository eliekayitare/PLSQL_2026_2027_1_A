-- Step 28.5: Test the January 2025 top 10 pickup zones
SET SERVEROUTPUT ON

DECLARE
    v_results     SYS_REFCURSOR;
    v_location_id TAXI_ZONES.LOCATION_ID%TYPE;
    v_borough     TAXI_ZONES.BOROUGH%TYPE;
    v_zone_name   TAXI_ZONES.ZONE_NAME%TYPE;
    v_trip_count  NUMBER;
    v_rank        NUMBER := 0;
    v_top_total   NUMBER := 0;
BEGIN
    PKG_TAXI_ANALYTICS.GET_TOP_PICKUP_ZONES(
        p_limit      => 10,
        p_results    => v_results,
        p_start_time => TIMESTAMP '2025-01-01 00:00:00',
        p_end_time   => TIMESTAMP '2025-02-01 00:00:00'
    );

    DBMS_OUTPUT.PUT_LINE('JANUARY 2025 - TOP 10 PICKUP ZONES');

    LOOP
        FETCH v_results
        INTO v_location_id, v_borough, v_zone_name, v_trip_count;
        EXIT WHEN v_results%NOTFOUND;

        v_rank := v_rank + 1;
        v_top_total := v_top_total + v_trip_count;

        DBMS_OUTPUT.PUT_LINE(
            v_rank || '. ' || v_zone_name || ' (' || v_borough ||
            ', ID ' || v_location_id || ') - ' ||
            TO_CHAR(v_trip_count, 'FM9,999,999') || ' pickups'
        );
    END LOOP;

    CLOSE v_results;

    DBMS_OUTPUT.PUT_LINE('Zones returned: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Pickups in these zones: ' ||
                         TO_CHAR(v_top_total, 'FM9,999,999'));
END;
/