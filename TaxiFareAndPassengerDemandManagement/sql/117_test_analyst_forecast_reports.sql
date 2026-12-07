SET SERVEROUTPUT ON

DECLARE
    TYPE t_numbers IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

    v_expected_totals t_numbers;

    v_test_user_id   user_accounts.user_id%TYPE;
    v_saved_actor_id user_accounts.user_id%TYPE;
    v_results        SYS_REFCURSOR;
    v_count          NUMBER;

    -- Columns returned by GET_PREDICTION_RUNS.
    v_run_id       NUMBER;
    v_model_name   VARCHAR2(100);
    v_version      VARCHAR2(50);
    v_train_start  TIMESTAMP;
    v_train_end    TIMESTAMP;
    v_test_start   TIMESTAMP;
    v_test_end     TIMESTAMP;
    v_status       VARCHAR2(20);
    v_mae          NUMBER;
    v_rmse         NUMBER;
    v_actor_id     NUMBER;
    v_runs_found   NUMBER := 0;

    -- Columns returned by GET_DAILY_TOTALS.
    v_forecast_day DATE;
    v_zone_count   NUMBER;
    v_daily_total  NUMBER;
    v_day_rows     NUMBER := 0;

    -- Columns returned by GET_ZONE_FORECASTS.
    v_location_id NUMBER;
    v_borough     VARCHAR2(100);
    v_zone_name   VARCHAR2(100);
    v_period_start TIMESTAMP;
    v_period_end   TIMESTAMP;
    v_prediction  NUMBER;
    v_zone_rows   NUMBER := 0;
    v_examples    NUMBER := 0;

    PROCEDURE open_report(p_report IN NUMBER)
    IS
    BEGIN
        CASE p_report
            WHEN 1 THEN
                pkg_analyst_forecast_reports.get_prediction_runs(v_results);
            WHEN 2 THEN
                pkg_analyst_forecast_reports.get_daily_totals(6, v_results);
            WHEN 3 THEN
                pkg_analyst_forecast_reports.get_zone_forecasts(6, v_results);
        END CASE;
    END open_report;

    PROCEDURE expect_denied (
        p_report IN NUMBER,
        p_expected_code IN NUMBER
    )
    IS
    BEGIN
        BEGIN
            open_report(p_report);
            CLOSE v_results;
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = p_expected_code THEN
                    RETURN;
                END IF;
                RAISE;
        END;

        RAISE_APPLICATION_ERROR(
            -20920, 'Report ' || p_report || ' unexpectedly allowed access.'
        );
    END expect_denied;

BEGIN
    SAVEPOINT analyst_forecast_reports_test;

    -- Remember the account linked to this session.
    SELECT user_id
    INTO v_saved_actor_id
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    -- Create and map a temporary active Analyst.
    pkg_user_security.create_user(
        'forecast_reports_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Forecast Reports Test',
        'forecast.reports.test@example.invalid',
        v_test_user_id
    );

    pkg_user_security.assign_role(v_test_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_test_user_id, 'ACTIVE');

    UPDATE taxi_login_map
    SET user_id = v_test_user_id
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(-20921, 'Expected one session mapping.');
    END IF;

    -- 1. Verify the three saved runs and their scores.
    pkg_analyst_forecast_reports.get_prediction_runs(v_results);

    LOOP
        FETCH v_results INTO
            v_run_id, v_model_name, v_version,
            v_train_start, v_train_end, v_test_start, v_test_end,
            v_status, v_mae, v_rmse, v_actor_id;
        EXIT WHEN v_results%NOTFOUND;

        IF v_run_id IN (4, 5, 6) THEN
            v_runs_found := v_runs_found + 1;

            IF v_status <> 'COMPLETED' OR v_actor_id <> v_saved_actor_id THEN
                RAISE_APPLICATION_ERROR(-20922, 'Saved run details differ.');
            END IF;

            IF v_run_id = 4 AND (
                v_model_name <> 'PREVIOUS_WEEK'
                OR NVL(ROUND(v_mae, 2), -1) <> 50.29
                OR NVL(ROUND(v_rmse, 2), -1) <> 162.79
            ) THEN
                RAISE_APPLICATION_ERROR(-20923, 'Previous-week run differs.');
            END IF;

            IF v_run_id = 5 AND (
                v_model_name <> 'THREE_WEEK_AVERAGE'
                OR NVL(ROUND(v_mae, 2), -1) <> 42.05
                OR NVL(ROUND(v_rmse, 2), -1) <> 132.96
            ) THEN
                RAISE_APPLICATION_ERROR(-20924, 'Three-week run differs.');
            END IF;

            IF v_run_id = 6 AND (
                v_model_name <> 'THREE_WEEK_AVERAGE'
                OR v_mae IS NOT NULL OR v_rmse IS NOT NULL
            ) THEN
                RAISE_APPLICATION_ERROR(-20925, 'February run differs.');
            END IF;
        END IF;
    END LOOP;

    CLOSE v_results;

    IF v_runs_found <> 3 THEN
        RAISE_APPLICATION_ERROR(-20926, 'Expected the three saved runs.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS - Three saved runs and scores returned');

    -- 2. Verify all seven February daily totals.
    v_expected_totals(1) := 119216;
    v_expected_totals(2) := 100978;
    v_expected_totals(3) := 88920;
    v_expected_totals(4) := 110150;
    v_expected_totals(5) := 116299;
    v_expected_totals(6) := 126372;
    v_expected_totals(7) := 117396;

    pkg_analyst_forecast_reports.get_daily_totals(6, v_results);

    LOOP
        FETCH v_results INTO v_forecast_day, v_zone_count, v_daily_total;
        EXIT WHEN v_results%NOTFOUND;

        v_day_rows := v_day_rows + 1;

        IF v_day_rows > 7 THEN
            RAISE_APPLICATION_ERROR(-20927, 'More than seven forecast days.');
        END IF;

        IF v_forecast_day <> DATE '2025-02-01' + v_day_rows - 1
           OR v_zone_count <> 265
           OR v_daily_total <> v_expected_totals(v_day_rows) THEN
            RAISE_APPLICATION_ERROR(
                -20928, 'Forecast total differs at day ' || v_day_rows
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            TO_CHAR(v_forecast_day, 'YYYY-MM-DD') || ' | Zones: ' ||
            v_zone_count || ' | Predicted pickups: ' ||
            TO_CHAR(v_daily_total, 'FM999,999,999')
        );
    END LOOP;

    CLOSE v_results;

    IF v_day_rows <> 7 THEN
        RAISE_APPLICATION_ERROR(-20929, 'Expected seven forecast days.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS - All seven February daily totals match');

    -- 3. Verify zone rows and the two checked 1 February examples.
    pkg_analyst_forecast_reports.get_zone_forecasts(6, v_results);

    LOOP
        FETCH v_results INTO
            v_location_id, v_borough, v_zone_name,
            v_period_start, v_period_end, v_prediction;
        EXIT WHEN v_results%NOTFOUND;

        v_zone_rows := v_zone_rows + 1;

        IF v_period_start = TIMESTAMP '2025-02-01 00:00:00' THEN
            IF v_location_id = 132 AND v_prediction = 3844 THEN
                v_examples := v_examples + 1;
            ELSIF v_location_id = 161 AND v_prediction = 4035 THEN
                v_examples := v_examples + 1;
            END IF;
        END IF;
    END LOOP;

    CLOSE v_results;

    IF v_zone_rows <> 1855 OR v_examples <> 2 THEN
        RAISE_APPLICATION_ERROR(-20930, 'Zone forecast results differ.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - 1,855 zone rows and both checked examples returned'
    );

    -- 4. A missing run must receive a clear error.
    BEGIN
        pkg_analyst_forecast_reports.get_daily_totals(-1, v_results);

        RAISE_APPLICATION_ERROR(
            -20931, 'A missing prediction run was unexpectedly accepted.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE <> -20087 THEN
                RAISE;
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('PASS - Missing prediction run denied');

    -- 5. An inactive account is denied all three reports.
    pkg_user_security.set_account_status(v_test_user_id, 'INACTIVE');

    FOR report_number IN 1..3 LOOP
        expect_denied(report_number, -20031);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('PASS - Inactive account denied all three reports');

    -- 6. An active Operator without the Analyst role is denied.
    pkg_user_security.set_account_status(v_test_user_id, 'ACTIVE');
    pkg_user_security.revoke_role(v_test_user_id, 'ANALYST');
    pkg_user_security.assign_role(v_test_user_id, 'OPERATOR');

    FOR report_number IN 1..3 LOOP
        expect_denied(report_number, -20032);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('PASS - Operator denied all three reports');

    ROLLBACK TO analyst_forecast_reports_test;

    DBMS_OUTPUT.PUT_LINE(
        'Temporary account and mapping changes rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO analyst_forecast_reports_test;
        RAISE;
END;
/