-- Step 28.14: Test January 2025 pickup demand by weekday
SET SERVEROUTPUT ON

DECLARE
    v_results           SYS_REFCURSOR;
    v_weekday           VARCHAR2(12);
    v_days_observed     NUMBER;
    v_total_pickups     NUMBER;
    v_avg_daily_pickups NUMBER;

    v_rows        NUMBER := 0;
    v_month_days  NUMBER := 0;
    v_month_trips NUMBER := 0;
BEGIN
    PKG_TAXI_PERIOD_REPORTS.GET_WEEKDAY_DEMAND(
        p_start_day => DATE '2025-01-01',
        p_end_day   => DATE '2025-02-01',
        p_results   => v_results
    );

    DBMS_OUTPUT.PUT_LINE('JANUARY 2025 - PICKUP DEMAND BY WEEKDAY');

    LOOP
        FETCH v_results
        INTO v_weekday, v_days_observed, v_total_pickups, v_avg_daily_pickups;
        EXIT WHEN v_results%NOTFOUND;

        v_rows        := v_rows + 1;
        v_month_days  := v_month_days + v_days_observed;
        v_month_trips := v_month_trips + v_total_pickups;

        DBMS_OUTPUT.PUT_LINE(
            v_rows || '. ' || v_weekday ||
            ' | Days: ' || v_days_observed ||
            ' | Pickups: ' || TO_CHAR(v_total_pickups, 'FM9,999,999') ||
            ' | Daily average: ' || TO_CHAR(v_avg_daily_pickups, 'FM9,999,999')
        );
    END LOOP;

    CLOSE v_results;

    IF v_rows <> 7 OR v_month_days <> 31 OR v_month_trips <> 3253288 THEN
        RAISE_APPLICATION_ERROR(
            -20970,
            'January totals differ. Weekdays: ' || v_rows ||
            ', days: ' || v_month_days || ', pickups: ' || v_month_trips
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: 7 weekdays, 31 days, 3,253,288 pickups.');
END;
/