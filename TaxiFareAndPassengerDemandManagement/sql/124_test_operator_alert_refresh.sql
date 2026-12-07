SET SERVEROUTPUT ON

DECLARE
    v_user_id     user_accounts.user_id%TYPE;
    v_run_id      prediction_runs.run_id%TYPE;
    v_rule_id     alert_rules.rule_id%TYPE;
    v_forecast_id demand_forecasts.forecast_id%TYPE;
    v_count       NUMBER;

    PROCEDURE expect_error (
        p_run_id        IN NUMBER,
        p_expected_code IN NUMBER
    )
    IS
    BEGIN
        BEGIN
            prc_operator_refresh_forecast_alerts(p_run_id);
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = p_expected_code THEN
                    RETURN;
                END IF;
                RAISE;
        END;

        RAISE_APPLICATION_ERROR(
            -20900,
            'Alert refresh unexpectedly succeeded.'
        );
    END expect_error;

BEGIN
    SAVEPOINT operator_alert_refresh_test;

    -- Create a temporary application account.
    pkg_user_security.create_user(
        'alert_refresh_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Alert Refresh Test',
        'alert.refresh.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    -- Temporarily map this Oracle session to the test account.
    UPDATE taxi_login_map
    SET user_id = v_user_id
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(-20901, 'Expected one session mapping.');
    END IF;

    v_run_id := seq_prediction_runs.NEXTVAL;
    v_rule_id := seq_alert_rules.NEXTVAL;
    v_forecast_id := seq_demand_forecasts.NEXTVAL;

    -- Create a completed test run and one forecast.
    INSERT INTO prediction_runs (
        run_id, model_name,
        training_start_date, training_end_date,
        test_start_date, test_end_date,
        run_status, run_completed_at, created_by_user_id
    )
    VALUES (
        v_run_id, 'ALERT_REFRESH_TEST',
        TIMESTAMP '2025-02-01 00:00:00',
        TIMESTAMP '2025-03-01 00:00:00',
        TIMESTAMP '2025-03-01 00:00:00',
        TIMESTAMP '2025-03-02 00:00:00',
        'COMPLETED', SYSTIMESTAMP, v_user_id
    );

    INSERT INTO demand_forecasts (
        forecast_id, run_id, location_id,
        forecast_period_start, forecast_period_end, predicted_pickups
    )
    VALUES (
        v_forecast_id, v_run_id, 161,
        TIMESTAMP '2025-03-01 00:00:00',
        TIMESTAMP '2025-03-02 00:00:00', 100
    );

    -- Create an active rule after the test run is complete.
    INSERT INTO alert_rules (
        rule_id, rule_name, metric_name, comparison_operator,
        threshold_value, window_minutes, location_id, is_active
    )
    VALUES (
        v_rule_id, 'TEST_OPERATOR_REFRESH',
        'FORECAST_DAILY_PICKUPS', '>=',
        100, 1440, 161, 'Y'
    );

    -- 1. An Analyst without the Operator role is denied.
    expect_error(v_run_id, -20032);

    -- 2. An inactive account is denied.
    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');
    expect_error(v_run_id, -20031);

    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE rule_id = v_rule_id
      AND forecast_id = v_forecast_id;

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(-20902, 'A denied call created an alert.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Analyst and inactive account denied without creating alerts'
    );

    -- 3. An active Operator can apply the rule.
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');
    pkg_user_security.revoke_role(v_user_id, 'ANALYST');
    pkg_user_security.assign_role(v_user_id, 'OPERATOR');

    prc_operator_refresh_forecast_alerts(v_run_id);

    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE rule_id = v_rule_id
      AND forecast_id = v_forecast_id
      AND alert_status = 'NEW'
      AND alert_level = 'HIGH';

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20903, 'Expected one new test alert.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Active Operator created the expected alert'
    );

    -- 4. Repeating the refresh must not duplicate the alert.
    prc_operator_refresh_forecast_alerts(v_run_id);

    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE rule_id = v_rule_id
      AND forecast_id = v_forecast_id;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20904, 'Duplicate test alerts found.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Repeated refresh did not duplicate the alert'
    );

    -- 5. Both successful refresh requests should be in the audit log.
    SELECT COUNT(*)
    INTO v_count
    FROM audit_log
    WHERE user_id = v_user_id
      AND db_username = SYS_CONTEXT('USERENV', 'SESSION_USER')
      AND action_type = 'FORECAST_ALERT_REFRESH'
      AND table_name = 'PREDICTION_RUNS'
      AND record_id = TO_CHAR(v_run_id);

    IF v_count <> 2 THEN
        RAISE_APPLICATION_ERROR(
            -20905, 'Expected two Operator refresh audit entries.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Both refresh requests recorded the Operator and run'
    );

    -- 6. A missing run must be denied.
    expect_error(-1, -20087);

    DBMS_OUTPUT.PUT_LINE('PASS - Missing prediction run denied');

    ROLLBACK TO operator_alert_refresh_test;

    DBMS_OUTPUT.PUT_LINE(
        'Temporary account, mapping, run, rule, forecast and alerts rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO operator_alert_refresh_test;
        RAISE;
END;
/