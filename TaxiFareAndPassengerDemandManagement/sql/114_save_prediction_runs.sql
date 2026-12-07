SET SERVEROUTPUT ON

DECLARE
    v_user_id         user_accounts.user_id%TYPE;
    v_previous_run_id prediction_runs.run_id%TYPE;
    v_average_run_id  prediction_runs.run_id%TYPE;
    v_february_run_id prediction_runs.run_id%TYPE;

    v_count NUMBER;
    v_mae   NUMBER;
    v_rmse  NUMBER;

    PROCEDURE check_forecast_count(p_run_id IN NUMBER)
    IS
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM demand_forecasts
        WHERE run_id = p_run_id;

        IF v_count <> 1855 THEN
            RAISE_APPLICATION_ERROR(
                -20930,
                'Expected 1,855 forecasts for run ' || p_run_id
            );
        END IF;
    END check_forecast_count;

BEGIN
    SAVEPOINT save_prediction_runs_start;

    -- Lock the mapped account while this setup runs.
    SELECT u.user_id
    INTO v_user_id
    FROM user_accounts u
    JOIN taxi_login_map m ON m.user_id = u.user_id
    WHERE m.oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'))
    FOR UPDATE OF u.account_status;

    -- Avoid creating the same demonstration runs twice.
    SELECT COUNT(*)
    INTO v_count
    FROM prediction_runs
    WHERE (
        model_name IN ('PREVIOUS_WEEK', 'THREE_WEEK_AVERAGE')
        AND test_start_date = TIMESTAMP '2025-01-25 00:00:00'
        AND test_end_date = TIMESTAMP '2025-02-01 00:00:00'
    )
    OR (
        model_name = 'THREE_WEEK_AVERAGE'
        AND training_start_date = TIMESTAMP '2025-01-11 00:00:00'
        AND training_end_date = TIMESTAMP '2025-02-01 00:00:00'
        AND test_start_date = TIMESTAMP '2025-02-01 00:00:00'
        AND test_end_date = TIMESTAMP '2025-02-08 00:00:00'
    );

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20931,
            'Matching prediction runs already exist. Inspect them before retrying.'
        );
    END IF;

    -- Create the historical comparison and February forecast.
    prc_compare_january_forecasts(
        v_previous_run_id,
        v_average_run_id
    );

    prc_forecast_february_week(v_february_run_id);

    -- Check the previous-week comparison score.
    SELECT mae, rmse
    INTO v_mae, v_rmse
    FROM prediction_runs
    WHERE run_id = v_previous_run_id
      AND model_name = 'PREVIOUS_WEEK'
      AND run_status = 'COMPLETED'
      AND created_by_user_id = v_user_id;

    IF v_mae IS NULL OR ROUND(v_mae, 2) <> 50.29
       OR v_rmse IS NULL OR ROUND(v_rmse, 2) <> 162.79 THEN
        RAISE_APPLICATION_ERROR(-20932, 'Previous-week scores differ.');
    END IF;

    -- Check the three-week-average comparison score.
    SELECT mae, rmse
    INTO v_mae, v_rmse
    FROM prediction_runs
    WHERE run_id = v_average_run_id
      AND model_name = 'THREE_WEEK_AVERAGE'
      AND run_status = 'COMPLETED'
      AND created_by_user_id = v_user_id;

    IF v_mae IS NULL OR ROUND(v_mae, 2) <> 42.05
       OR v_rmse IS NULL OR ROUND(v_rmse, 2) <> 132.96 THEN
        RAISE_APPLICATION_ERROR(-20933, 'Three-week-average scores differ.');
    END IF;

    -- The February run has been generated but has not been evaluated.
    SELECT COUNT(*)
    INTO v_count
    FROM prediction_runs
    WHERE run_id = v_february_run_id
      AND model_name = 'THREE_WEEK_AVERAGE'
      AND run_status = 'COMPLETED'
      AND created_by_user_id = v_user_id
      AND mae IS NULL
      AND rmse IS NULL
      AND mape IS NULL;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20934, 'February run details differ.');
    END IF;

    check_forecast_count(v_previous_run_id);
    check_forecast_count(v_average_run_id);
    check_forecast_count(v_february_run_id);

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Three prediction runs saved with 1,855 forecasts each'
    );
    DBMS_OUTPUT.PUT_LINE(
        'Previous-week comparison run ID: ' || v_previous_run_id
    );
    DBMS_OUTPUT.PUT_LINE(
        'Three-week comparison run ID: ' || v_average_run_id
    );
    DBMS_OUTPUT.PUT_LINE(
        'February forecast run ID: ' || v_february_run_id
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO save_prediction_runs_start;
        RAISE;
END;
/