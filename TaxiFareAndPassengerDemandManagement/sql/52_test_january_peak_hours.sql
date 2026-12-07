-- Step 28.12: Test the peak-hours procedure for January 2025
SET SERVEROUTPUT ON

DECLARE
    v_results       SYS_REFCURSOR;
    v_hour_label    VARCHAR2(5);
    v_pickup_trips  NUMBER;
    v_pct_of_period NUMBER;
    v_period_total  NUMBER;
    v_rows          NUMBER := 0;
BEGIN
    PKG_TAXI_PERIOD_REPORTS.GET_PEAK_HOURS(
        p_start_day => DATE '2025-01-01',
        p_end_day   => DATE '2025-02-01',
        p_results   => v_results
    );

    DBMS_OUTPUT.PUT_LINE('JANUARY 2025 - FIVE BUSIEST PICKUP HOURS');

    LOOP
        FETCH v_results
        INTO v_hour_label, v_pickup_trips, v_pct_of_period, v_period_total;
        EXIT WHEN v_results%NOTFOUND;

        v_rows := v_rows + 1;

        DBMS_OUTPUT.PUT_LINE(
            v_rows || '. ' || v_hour_label || ' - ' ||
            TO_CHAR(v_pickup_trips, 'FM9,999,999') || ' pickups | ' ||
            TO_CHAR(v_pct_of_period, 'FM990.00') || '% of ' ||
            TO_CHAR(v_period_total, 'FM9,999,999')
        );
    END LOOP;

    CLOSE v_results;
    DBMS_OUTPUT.PUT_LINE('Hours returned: ' || v_rows);
END;
/