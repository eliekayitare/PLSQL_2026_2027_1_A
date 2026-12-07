SET SERVEROUTPUT ON

DECLARE
    v_user_id         user_accounts.user_id%TYPE;
    v_previous_run_id prediction_runs.run_id%TYPE;
    v_average_run_id  prediction_runs.run_id%TYPE;
    v_mae             prediction_runs.mae%TYPE;
    v_rmse            prediction_runs.rmse%TYPE;
    v_count           NUMBER;
    v_prediction      demand_forecasts.predicted_pickups%TYPE;

    PROCEDURE check_run (
        p_run_id       IN NUMBER,
        p_model_name   IN VARCHAR2,
        p_expected_mae IN NUMBER,
        p_expected_rmse IN NUMBER
    )
    IS
    BEGIN
        SELECT mae, rmse
        INTO v_mae, v_rmse
        FROM prediction_runs
        WHERE run_id = p_run_id
          AND model_name = p_model_name
          AND run_status = 'COMPLETED'
          AND created_by_user_id = v_user_id
          AND training_start_date = TIMESTAMP '2025-01-04 00:00:00'
          AND training_end_date = TIMESTAMP '2025-01-25 00:00:00'
          AND test_start_date = TIMESTAMP '2025-01-25 00:00:00'
          AND test_end_date = TIMESTAMP '2025-02-01 00:00:00'
          AND run_completed_at IS NOT NULL;

        IF v_mae IS NULL OR ROUND(v_mae, 2) <> p_expected_mae
           OR v_rmse IS NULL OR ROUND(v_rmse, 2) <> p_expected_rmse THEN
            RAISE_APPLICATION_ERROR(
                -20950, 'Scores differ for ' || p_model_name
            );
        END IF;

        SELECT COUNT(*)
        INTO v_count
        FROM demand_forecasts
        WHERE run_id = p_run_id
          AND forecast_period_start >= TIMESTAMP '2025-01-25 00:00:00'
          AND forecast_period_start <  TIMESTAMP '2025-02-01 00:00:00'
          AND forecast_period_end =
              forecast_period_start + INTERVAL '1' DAY;

        IF v_count <> 1855 THEN
            RAISE_APPLICATION_ERROR(
                -20951, 'Expected 1,855 forecasts for ' || p_model_name
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'PASS - ' || p_model_name ||
            ' | Forecasts: ' || TO_CHAR(v_count, 'FM9,999') ||
            ' | MAE: ' || TO_CHAR(v_mae, 'FM990.00') ||
            ' | RMSE: ' || TO_CHAR(v_rmse, 'FM990.00')
        );
    END check_run;

    PROCEDURE check_prediction (
        p_run_id   IN NUMBER,
        p_location IN NUMBER,
        p_expected IN NUMBER
    )
    IS
    BEGIN
        SELECT predicted_pickups
        INTO v_prediction
        FROM demand_forecasts
        WHERE run_id = p_run_id
          AND location_id = p_location
          AND forecast_period_start =
              TIMESTAMP '2025-01-25 00:00:00';

        IF v_prediction <> p_expected THEN
            RAISE_APPLICATION_ERROR(
                -20952,
                'Prediction differs for zone ' || p_location
            );
        END IF;
    END check_prediction;

    PROCEDURE expect_denied(p_expected_code IN NUMBER)
    IS
        v_unused_previous NUMBER;
        v_unused_average  NUMBER;
    BEGIN
        BEGIN
            prc_compare_january_forecasts(
                v_unused_previous,
                v_unused_average
            );
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = p_expected_code THEN
                    RETURN;
                END IF;
                RAISE;
        END;

        RAISE_APPLICATION_ERROR(
            -20953, 'Forecast comparison unexpectedly allowed access.'
        );
    END expect_denied;

BEGIN
    SAVEPOINT forecast_comparison_test;

    -- Create a temporary active Analyst.
    pkg_user_security.create_user(
        'forecast_comparison_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Forecast Comparison Test',
        'forecast.comparison.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID')),
        v_user_id
    );

    -- Run both historical methods.
    prc_compare_january_forecasts(
        v_previous_run_id,
        v_average_run_id
    );

    check_run(v_previous_run_id, 'PREVIOUS_WEEK', 50.29, 162.79);
    check_run(v_average_run_id, 'THREE_WEEK_AVERAGE', 42.05, 132.96);

    -- Verify the two examples from Step 30.4.
    check_prediction(v_previous_run_id, 132, 3615);
    check_prediction(v_average_run_id, 132, 4268);
    check_prediction(v_previous_run_id, 161, 4053);
    check_prediction(v_average_run_id, 161, 3980);

    DBMS_OUTPUT.PUT_LINE(
        'PASS - JFK and Midtown predictions match the checked examples'
    );

    -- An inactive account must be denied.
    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');
    expect_denied(-20031);

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Inactive account denied the forecast comparison'
    );

    -- An Operator without the Analyst role must be denied.
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');
    pkg_user_security.revoke_role(v_user_id, 'ANALYST');
    pkg_user_security.assign_role(v_user_id, 'OPERATOR');
    expect_denied(-20032);

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Operator denied the forecast comparison'
    );

    ROLLBACK TO forecast_comparison_test;
    DBMS_OUTPUT.PUT_LINE(
        'Test accounts, runs, forecasts and audit entries rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO forecast_comparison_test;
        RAISE;
END;
/