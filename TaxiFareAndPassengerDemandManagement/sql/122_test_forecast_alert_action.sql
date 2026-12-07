SET SERVEROUTPUT ON

DECLARE
    v_run_id        prediction_runs.run_id%TYPE;
    v_global_rule   alert_rules.rule_id%TYPE;
    v_zone_rule     alert_rules.rule_id%TYPE;
    v_inactive_rule alert_rules.rule_id%TYPE;
    v_short_rule    alert_rules.rule_id%TYPE;

    v_below_id      demand_forecasts.forecast_id%TYPE;
    v_exact_id      demand_forecasts.forecast_id%TYPE;
    v_other_id      demand_forecasts.forecast_id%TYPE;
    v_two_day_id    demand_forecasts.forecast_id%TYPE;

    v_count         NUMBER;
    v_matched       NUMBER;
    v_user_id       user_accounts.user_id%TYPE;

BEGIN
    SAVEPOINT forecast_alert_test;

    SELECT user_id
    INTO v_user_id
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    v_run_id := seq_prediction_runs.NEXTVAL;
    v_global_rule := seq_alert_rules.NEXTVAL;
    v_zone_rule := seq_alert_rules.NEXTVAL;
    v_inactive_rule := seq_alert_rules.NEXTVAL;
    v_short_rule := seq_alert_rules.NEXTVAL;

    v_below_id := seq_demand_forecasts.NEXTVAL;
    v_exact_id := seq_demand_forecasts.NEXTVAL;
    v_other_id := seq_demand_forecasts.NEXTVAL;
    v_two_day_id := seq_demand_forecasts.NEXTVAL;

    -- Temporary run used only for the trigger test.
    INSERT INTO prediction_runs (
        run_id, model_name,
        training_start_date, training_end_date,
        test_start_date, test_end_date,
        run_status, created_by_user_id
    )
    VALUES (
        v_run_id, 'ALERT_TRIGGER_TEST',
        TIMESTAMP '2025-01-01 00:00:00',
        TIMESTAMP '2025-02-01 00:00:00',
        TIMESTAMP '2025-02-01 00:00:00',
        TIMESTAMP '2025-02-05 00:00:00',
        'RUNNING', v_user_id
    );

    -- Active rule applying to all zones.
    INSERT INTO alert_rules (
        rule_id, rule_name, metric_name, comparison_operator,
        threshold_value, window_minutes, location_id, is_active
    )
    VALUES (
        v_global_rule, 'TEST_FORECAST_GLOBAL',
        'FORECAST_DAILY_PICKUPS', '>=',
        100, 1440, NULL, 'Y'
    );

    -- Active rule applying only to Midtown Center.
    INSERT INTO alert_rules (
        rule_id, rule_name, metric_name, comparison_operator,
        threshold_value, window_minutes, location_id, is_active
    )
    VALUES (
        v_zone_rule, 'TEST_FORECAST_MIDTOWN',
        'FORECAST_DAILY_PICKUPS', '>=',
        100, NULL, 161, 'Y'
    );

    -- This rule must be ignored because it is inactive.
    INSERT INTO alert_rules (
        rule_id, rule_name, metric_name, comparison_operator,
        threshold_value, window_minutes, location_id, is_active
    )
    VALUES (
        v_inactive_rule, 'TEST_FORECAST_INACTIVE',
        'FORECAST_DAILY_PICKUPS', '>=',
        0, 1440, NULL, 'N'
    );

    -- This rule must be ignored because its window is not daily.
    INSERT INTO alert_rules (
        rule_id, rule_name, metric_name, comparison_operator,
        threshold_value, window_minutes, location_id, is_active
    )
    VALUES (
        v_short_rule, 'TEST_FORECAST_SHORT_WINDOW',
        'FORECAST_DAILY_PICKUPS', '>=',
        0, 60, NULL, 'Y'
    );

    -- Below threshold.
    INSERT INTO demand_forecasts (
        forecast_id, run_id, location_id,
        forecast_period_start, forecast_period_end, predicted_pickups
    )
    VALUES (
        v_below_id, v_run_id, 161,
        TIMESTAMP '2025-02-01 00:00:00',
        TIMESTAMP '2025-02-02 00:00:00', 99
    );

    -- Exactly at threshold, in Midtown.
    INSERT INTO demand_forecasts (
        forecast_id, run_id, location_id,
        forecast_period_start, forecast_period_end, predicted_pickups
    )
    VALUES (
        v_exact_id, v_run_id, 161,
        TIMESTAMP '2025-02-02 00:00:00',
        TIMESTAMP '2025-02-03 00:00:00', 100
    );

    -- Above threshold, in a different zone.
    INSERT INTO demand_forecasts (
        forecast_id, run_id, location_id,
        forecast_period_start, forecast_period_end, predicted_pickups
    )
    VALUES (
        v_other_id, v_run_id, 132,
        TIMESTAMP '2025-02-02 00:00:00',
        TIMESTAMP '2025-02-03 00:00:00', 120
    );

    -- A two-day period must not match the daily rules.
    INSERT INTO demand_forecasts (
        forecast_id, run_id, location_id,
        forecast_period_start, forecast_period_end, predicted_pickups
    )
    VALUES (
        v_two_day_id, v_run_id, 161,
        TIMESTAMP '2025-02-03 00:00:00',
        TIMESTAMP '2025-02-05 00:00:00', 120
    );

    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE rule_id IN (
        v_global_rule, v_zone_rule, v_inactive_rule, v_short_rule
    );

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20910, 'Alerts appeared before the run was completed.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - No test alerts before run completion'
    );

    -- This status change should fire the trigger.
    UPDATE prediction_runs
    SET run_status = 'COMPLETED',
        run_completed_at = SYSTIMESTAMP
    WHERE run_id = v_run_id;

    -- Expect exactly three alerts from the two active daily rules.
    SELECT
        COUNT(*),
        COUNT(CASE
            WHEN alert_status = 'NEW'
             AND alert_level = 'HIGH'
             AND (
                 (rule_id = v_global_rule AND forecast_id = v_exact_id)
                 OR
                 (rule_id = v_global_rule AND forecast_id = v_other_id)
                 OR
                 (rule_id = v_zone_rule AND forecast_id = v_exact_id)
             )
            THEN 1
        END)
    INTO v_count, v_matched
    FROM alerts
    WHERE rule_id IN (
        v_global_rule, v_zone_rule, v_inactive_rule, v_short_rule
    );

    IF v_count <> 3 OR v_matched <> 3 THEN
        RAISE_APPLICATION_ERROR(
            -20911, 'Expected exactly three matching test alerts.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Threshold, location, active rule and daily window checks'
    );

    -- Applying the same rules again must not create duplicates.
    prc_apply_forecast_alert_rules(v_run_id);

    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE rule_id IN (
        v_global_rule, v_zone_rule, v_inactive_rule, v_short_rule
    );

    IF v_count <> 3 THEN
        RAISE_APPLICATION_ERROR(-20912, 'Duplicate test alerts were created.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Reapplying the rules created no duplicate alerts'
    );

    ROLLBACK TO forecast_alert_test;
    DBMS_OUTPUT.PUT_LINE(
        'Temporary run, forecasts, rules and alerts rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO forecast_alert_test;
        RAISE;
END;
/