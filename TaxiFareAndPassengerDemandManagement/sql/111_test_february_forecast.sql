SET SERVEROUTPUT ON

DECLARE
    v_user_id      user_accounts.user_id%TYPE;
    v_run_id       prediction_runs.run_id%TYPE;
    v_count        NUMBER;
    v_valid_period NUMBER;
    v_prediction   demand_forecasts.predicted_pickups%TYPE;
    v_expected     NUMBER;

    -- Compare one 1 February prediction with an independent trip count.
    PROCEDURE check_example (
        p_location_id IN NUMBER,
        p_zone_name   IN VARCHAR2,
        p_expected    IN NUMBER
    )
    IS
    BEGIN
        SELECT predicted_pickups
        INTO v_prediction
        FROM demand_forecasts
        WHERE run_id = v_run_id
          AND location_id = p_location_id
          AND forecast_period_start =
              TIMESTAMP '2025-02-01 00:00:00';

        SELECT ROUND(COUNT(*) / 3)
        INTO v_expected
        FROM taxi_trips
        WHERE pu_location_id = p_location_id
          AND (
              (
                  pickup_datetime >= TIMESTAMP '2025-01-11 00:00:00'
                  AND pickup_datetime < TIMESTAMP '2025-01-12 00:00:00'
              )
              OR
              (
                  pickup_datetime >= TIMESTAMP '2025-01-18 00:00:00'
                  AND pickup_datetime < TIMESTAMP '2025-01-19 00:00:00'
              )
              OR
              (
                  pickup_datetime >= TIMESTAMP '2025-01-25 00:00:00'
                  AND pickup_datetime < TIMESTAMP '2025-01-26 00:00:00'
              )
          );

        IF v_prediction <> v_expected OR v_prediction <> p_expected THEN
            RAISE_APPLICATION_ERROR(
                -20940, 'February prediction differs for ' || p_zone_name
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'PASS - 1 February ' || p_zone_name ||
            ' prediction: ' || TO_CHAR(v_prediction, 'FM9,999,999')
        );
    END check_example;

    PROCEDURE expect_denied(p_expected_code IN NUMBER)
    IS
        v_unused_run_id NUMBER;
    BEGIN
        BEGIN
            prc_forecast_february_week(v_unused_run_id);
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = p_expected_code THEN
                    RETURN;
                END IF;
                RAISE;
        END;

        RAISE_APPLICATION_ERROR(
            -20941, 'February forecast unexpectedly allowed access.'
        );
    END expect_denied;

BEGIN
    SAVEPOINT february_forecast_test;

    -- Create a temporary active Analyst.
    pkg_user_security.create_user(
        'february_forecast_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary February Forecast Test',
        'february.forecast.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID')),
        v_user_id
    );

    prc_forecast_february_week(v_run_id);

    -- Check the stored run, its actor, dates and unevaluated metrics.
    SELECT COUNT(*)
    INTO v_count
    FROM prediction_runs
    WHERE run_id = v_run_id
      AND model_name = 'THREE_WEEK_AVERAGE'
      AND run_status = 'COMPLETED'
      AND created_by_user_id = v_user_id
      AND training_start_date = TIMESTAMP '2025-01-11 00:00:00'
      AND training_end_date = TIMESTAMP '2025-02-01 00:00:00'
      AND test_start_date = TIMESTAMP '2025-02-01 00:00:00'
      AND test_end_date = TIMESTAMP '2025-02-08 00:00:00'
      AND run_completed_at IS NOT NULL
      AND mae IS NULL
      AND rmse IS NULL
      AND mape IS NULL;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20942, 'February run details differ.');
    END IF;

    -- Check the number and period of the stored forecasts.
    SELECT
        COUNT(*),
        COUNT(CASE
            WHEN forecast_period_start >= TIMESTAMP '2025-02-01 00:00:00'
             AND forecast_period_start <  TIMESTAMP '2025-02-08 00:00:00'
             AND forecast_period_end =
                 forecast_period_start + INTERVAL '1' DAY
             AND predicted_pickups >= 0
            THEN 1
        END)
    INTO v_count, v_valid_period
    FROM demand_forecasts
    WHERE run_id = v_run_id;

    IF v_count <> 1855 OR v_valid_period <> 1855 THEN
        RAISE_APPLICATION_ERROR(
            -20943, 'Expected 1,855 valid February forecast rows.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - February run has 1,855 valid zone-day forecasts'
    );

    check_example(132, 'JFK Airport', 3844);
    check_example(161, 'Midtown Center', 4035);

    -- Inactive accounts must be denied.
    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');
    expect_denied(-20031);

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Inactive account denied the February forecast'
    );

    -- An Operator without the Analyst role must be denied.
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');
    pkg_user_security.revoke_role(v_user_id, 'ANALYST');
    pkg_user_security.assign_role(v_user_id, 'OPERATOR');
    expect_denied(-20032);

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Operator denied the February forecast'
    );

    ROLLBACK TO february_forecast_test;
    DBMS_OUTPUT.PUT_LINE(
        'Test account, run, forecasts and audit entries rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO february_forecast_test;
        RAISE;
END;
/