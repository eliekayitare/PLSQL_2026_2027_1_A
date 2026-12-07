SET SERVEROUTPUT ON

DECLARE
    TYPE t_weekday_names IS TABLE OF VARCHAR2(12) INDEX BY PLS_INTEGER;
    TYPE t_numbers IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

    v_expected_names  t_weekday_names;
    v_expected_days   t_numbers;
    v_expected_trips  t_numbers;

    v_user_id           user_accounts.user_id%TYPE;
    v_results           SYS_REFCURSOR;
    v_weekday           VARCHAR2(12);
    v_days_observed     NUMBER;
    v_total_pickups     NUMBER;
    v_avg_daily_pickups NUMBER;

    v_rows        NUMBER := 0;
    v_month_days  NUMBER := 0;
    v_month_trips NUMBER := 0;

BEGIN
    SAVEPOINT protected_weekday_test;

    -- Create a temporary active Analyst for the protected report.
    pkg_user_security.create_user(
        'weekday_report_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Weekday Report Test',
        'weekday.report.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID')),
        v_user_id
    );

    -- Expected results verified during Step 28.
    v_expected_names(1) := 'Thursday';
    v_expected_names(2) := 'Saturday';
    v_expected_names(3) := 'Friday';
    v_expected_names(4) := 'Wednesday';
    v_expected_names(5) := 'Tuesday';
    v_expected_names(6) := 'Sunday';
    v_expected_names(7) := 'Monday';

    v_expected_days(1) := 5;
    v_expected_days(2) := 4;
    v_expected_days(3) := 5;
    v_expected_days(4) := 5;
    v_expected_days(5) := 4;
    v_expected_days(6) := 4;
    v_expected_days(7) := 4;

    v_expected_trips(1) := 571763;
    v_expected_trips(2) := 451457;
    v_expected_trips(3) := 544107;
    v_expected_trips(4) := 537135;
    v_expected_trips(5) := 426217;
    v_expected_trips(6) := 379040;
    v_expected_trips(7) := 343569;

    pkg_analyst_reports.get_weekday_demand(
        p_start_day => DATE '2025-01-01',
        p_end_day   => DATE '2025-02-01',
        p_results   => v_results
    );

    DBMS_OUTPUT.PUT_LINE('JANUARY 2025 - PROTECTED WEEKDAY REPORT');

    LOOP
        FETCH v_results
        INTO v_weekday, v_days_observed, v_total_pickups, v_avg_daily_pickups;
        EXIT WHEN v_results%NOTFOUND;

        v_rows := v_rows + 1;

        IF v_rows > 7 THEN
            RAISE_APPLICATION_ERROR(-20970, 'More than seven weekday rows.');
        END IF;

        IF NVL(v_weekday, '?') <> v_expected_names(v_rows)
           OR NVL(v_days_observed, -1) <> v_expected_days(v_rows)
           OR NVL(v_total_pickups, -1) <> v_expected_trips(v_rows)
           OR NVL(v_avg_daily_pickups, -1) <>
              ROUND(v_expected_trips(v_rows) / v_expected_days(v_rows)) THEN
            RAISE_APPLICATION_ERROR(
                -20971, 'Weekday result differs at rank ' || v_rows
            );
        END IF;

        v_month_days := v_month_days + v_days_observed;
        v_month_trips := v_month_trips + v_total_pickups;

        DBMS_OUTPUT.PUT_LINE(
            v_weekday || ' | Days: ' || v_days_observed ||
            ' | Pickups: ' || TO_CHAR(v_total_pickups, 'FM9,999,999') ||
            ' | Daily average: ' ||
            TO_CHAR(v_avg_daily_pickups, 'FM9,999,999')
        );
    END LOOP;

    CLOSE v_results;

    IF v_rows <> 7 OR v_month_days <> 31 OR v_month_trips <> 3253288 THEN
        RAISE_APPLICATION_ERROR(
            -20972, 'January weekday totals differ.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - All seven protected weekday results match Step 28'
    );
    DBMS_OUTPUT.PUT_LINE(
        'PASS - 31 days and 3,253,288 January pickups'
    );

    ROLLBACK TO protected_weekday_test;
    DBMS_OUTPUT.PUT_LINE(
        'Temporary account, mapping, roles and audit rows rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO protected_weekday_test;
        RAISE;
END;
/