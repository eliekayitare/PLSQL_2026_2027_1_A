SET SERVEROUTPUT ON

DECLARE
    v_user_id        user_accounts.user_id%TYPE;
    v_rule_id        alert_rules.rule_id%TYPE;
    v_count          NUMBER;
    v_expected       NUMBER;
    v_created        NUMBER;
    v_valid_created  NUMBER;
BEGIN
    SAVEPOINT configure_forecast_alerts_start;

    -- Confirm this is the active local database-session account.
    SELECT u.user_id
    INTO v_user_id
    FROM user_accounts u
    JOIN taxi_login_map m ON m.user_id = u.user_id
    WHERE m.oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'))
      AND u.username = 'database_session_analyst'
      AND u.account_status = 'ACTIVE'
    FOR UPDATE OF u.account_status;

    -- Confirm run 6 is the saved February forecast.
    SELECT COUNT(*)
    INTO v_count
    FROM prediction_runs
    WHERE run_id = 6
      AND model_name = 'THREE_WEEK_AVERAGE'
      AND test_start_date = TIMESTAMP '2025-02-01 00:00:00'
      AND test_end_date = TIMESTAMP '2025-02-08 00:00:00'
      AND run_status = 'COMPLETED';

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20880, 'The expected February forecast run was not found.'
        );
    END IF;

    -- Stop if a daily forecast rule is already active or the name exists.
    SELECT COUNT(*)
    INTO v_count
    FROM alert_rules
    WHERE rule_name = 'HIGH_FORECAST_DAILY_PICKUPS'
       OR (
           metric_name = 'FORECAST_DAILY_PICKUPS'
           AND is_active = 'Y'
       );

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20881, 'A matching or active daily forecast rule already exists.'
        );
    END IF;

    -- Independently count forecasts that meet the threshold.
    SELECT COUNT(*)
    INTO v_expected
    FROM demand_forecasts
    WHERE run_id = 6
      AND forecast_period_end =
          forecast_period_start + INTERVAL '1' DAY
      AND predicted_pickups >= 2847;

    IF v_expected = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20882, 'No February forecasts meet the demonstration threshold.'
        );
    END IF;

    -- The database owner bootstraps these roles for the local session.
    pkg_user_security.assign_role(v_user_id, 'ADMINISTRATOR');
    pkg_user_security.assign_role(v_user_id, 'OPERATOR');

    -- Create the rule through the protected Administrator action.
    prc_admin_create_forecast_rule(
        p_rule_name           => 'HIGH_FORECAST_DAILY_PICKUPS',
        p_comparison_operator => '>=',
        p_threshold_value     => 2847,
        p_rule_id             => v_rule_id,
        p_location_id         => NULL
    );

    -- Apply the active rule to the already-completed February run.
    prc_operator_refresh_forecast_alerts(6);

    SELECT
        COUNT(*),
        COUNT(CASE
            WHEN f.run_id = 6
             AND f.predicted_pickups >= 2847
             AND f.forecast_period_end =
                 f.forecast_period_start + INTERVAL '1' DAY
             AND a.alert_status = 'NEW'
             AND a.alert_level = 'HIGH'
            THEN 1
        END)
    INTO v_created, v_valid_created
    FROM alerts a
    JOIN demand_forecasts f ON f.forecast_id = a.forecast_id
    WHERE a.rule_id = v_rule_id;

    IF v_created <> v_expected OR v_valid_created <> v_expected THEN
        RAISE_APPLICATION_ERROR(
            -20883, 'Created alerts do not match the expected forecast count.'
        );
    END IF;

    -- Verify that both protected actions recorded the local actor.
    SELECT COUNT(*)
    INTO v_count
    FROM audit_log
    WHERE user_id = v_user_id
      AND db_username = SYS_CONTEXT('USERENV', 'SESSION_USER')
      AND (
          (
              action_type = 'ALERT_RULE_CREATED'
              AND table_name = 'ALERT_RULES'
              AND record_id = TO_CHAR(v_rule_id)
          )
          OR
          (
              action_type = 'FORECAST_ALERT_REFRESH'
              AND table_name = 'PREDICTION_RUNS'
              AND record_id = '6'
          )
      );

    IF v_count <> 2 THEN
        RAISE_APPLICATION_ERROR(
            -20884, 'Expected two setup audit entries.'
        );
    END IF;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Administrator and Operator roles assigned to the local session account'
    );
    DBMS_OUTPUT.PUT_LINE(
        'PASS - Daily forecast rule created and applied to run 6'
    );
    DBMS_OUTPUT.PUT_LINE('Rule ID: ' || v_rule_id);
    DBMS_OUTPUT.PUT_LINE('Threshold: 2,847 predicted pickups');
    DBMS_OUTPUT.PUT_LINE('Expected alerts: ' || v_expected);
    DBMS_OUTPUT.PUT_LINE('Created alerts: ' || v_created);
    DBMS_OUTPUT.PUT_LINE('PASS - Rule creation and refresh recorded in audit history');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO configure_forecast_alerts_start;
        RAISE;
END;
/