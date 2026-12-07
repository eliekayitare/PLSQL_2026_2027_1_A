SET SERVEROUTPUT ON

DECLARE
    v_user_id       user_accounts.user_id%TYPE;
    v_original_user user_accounts.user_id%TYPE;
    v_rule_id       alert_rules.rule_id%TYPE;
    v_test_alert_id alerts.alert_id%TYPE;
    v_results       SYS_REFCURSOR;

    -- Columns returned by GET_FORECAST_ALERTS.
    v_alert_id      alerts.alert_id%TYPE;
    v_location_id   taxi_zones.location_id%TYPE;
    v_borough       taxi_zones.borough%TYPE;
    v_zone_name     taxi_zones.zone_name%TYPE;
    v_period_start  demand_forecasts.forecast_period_start%TYPE;
    v_prediction    demand_forecasts.predicted_pickups%TYPE;
    v_comparison    alert_rules.comparison_operator%TYPE;
    v_threshold     alert_rules.threshold_value%TYPE;
    v_level         alerts.alert_level%TYPE;
    v_status        alerts.alert_status%TYPE;
    v_message       alerts.alert_message%TYPE;
    v_ack_user      alerts.acknowledged_by_user_id%TYPE;
    v_ack_at        alerts.acknowledged_at%TYPE;
    v_resolved_at   alerts.resolved_at%TYPE;

    v_rows          NUMBER := 0;
    v_expected      NUMBER;
    v_count         NUMBER;
    v_matching      NUMBER;

    PROCEDURE expect_error (
        p_action   IN VARCHAR2,
        p_expected IN NUMBER
    )
    IS
    BEGIN
        BEGIN
            CASE p_action
                WHEN 'REPORT' THEN
                    pkg_operator_alerts.get_forecast_alerts(6, v_results);
                    CLOSE v_results;

                WHEN 'STATUS' THEN
                    pkg_operator_alerts.set_alert_status(
                        v_test_alert_id, 'ACKNOWLEDGED'
                    );

                WHEN 'MISSING RUN' THEN
                    pkg_operator_alerts.get_forecast_alerts(-1, v_results);
                    CLOSE v_results;

                WHEN 'MISSING ALERT' THEN
                    pkg_operator_alerts.set_alert_status(-1, 'NEW');

                WHEN 'INVALID STATUS' THEN
                    pkg_operator_alerts.set_alert_status(
                        v_test_alert_id, 'INVALID'
                    );
            END CASE;
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = p_expected THEN
                    RETURN;
                END IF;
                RAISE;
        END;

        RAISE_APPLICATION_ERROR(
            -20860, p_action || ' unexpectedly succeeded.'
        );
    END expect_error;

BEGIN
    SAVEPOINT operator_alerts_test;

    SELECT user_id
    INTO v_original_user
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    SELECT rule_id
    INTO v_rule_id
    FROM alert_rules
    WHERE rule_name = 'HIGH_FORECAST_DAILY_PICKUPS';

    -- Create a temporary active Operator.
    pkg_user_security.create_user(
        'operator_alerts_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Operator Alerts Test',
        'operator.alerts.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'OPERATOR');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    UPDATE taxi_login_map
    SET user_id = v_user_id
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(-20861, 'Expected one session mapping.');
    END IF;

    -- 1. Count forecasts that meet the saved rule independently.
    SELECT COUNT(*)
    INTO v_expected
    FROM demand_forecasts
    WHERE run_id = 6
      AND predicted_pickups >= 2847
      AND forecast_period_end =
          forecast_period_start + INTERVAL '1' DAY;

    -- Read the saved alerts through the protected report.
    pkg_operator_alerts.get_forecast_alerts(6, v_results);

    DBMS_OUTPUT.PUT_LINE('FIRST FIVE SAVED FEBRUARY FORECAST ALERTS');

    LOOP
        FETCH v_results INTO
            v_alert_id, v_location_id, v_borough, v_zone_name,
            v_period_start, v_prediction, v_comparison, v_threshold,
            v_level, v_status, v_message, v_ack_user, v_ack_at,
            v_resolved_at;
        EXIT WHEN v_results%NOTFOUND;

        v_rows := v_rows + 1;

        IF v_period_start < TIMESTAMP '2025-02-01 00:00:00'
           OR v_period_start >= TIMESTAMP '2025-02-08 00:00:00'
           OR v_prediction < 2847
           OR v_comparison <> '>='
           OR v_threshold <> 2847
           OR v_level <> 'HIGH'
           OR v_status <> 'NEW'
           OR v_message IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20862, 'Unexpected saved alert at row ' || v_rows
            );
        END IF;

        IF v_rows <= 5 THEN
            DBMS_OUTPUT.PUT_LINE(
                TO_CHAR(v_period_start, 'YYYY-MM-DD') || ' | ' ||
                v_zone_name || ' | Predicted pickups: ' ||
                TO_CHAR(v_prediction, 'FM999,999,999')
            );
        END IF;
    END LOOP;

    CLOSE v_results;

    IF v_rows <> 93 OR v_rows <> v_expected THEN
        RAISE_APPLICATION_ERROR(
            -20863, 'Expected 93 matching February forecast alerts.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Protected report returned all 93 matching alerts'
    );

    -- 2. Create a separate temporary alert for status testing.
    v_test_alert_id := seq_alerts.NEXTVAL;

    INSERT INTO alerts (
        alert_id, rule_id, location_id,
        alert_message, alert_level, alert_status
    )
    VALUES (
        v_test_alert_id, v_rule_id, 161,
        'Temporary protected action test', 'HIGH', 'NEW'
    );

    pkg_operator_alerts.set_alert_status(
        v_test_alert_id, 'acknowledged'
    );

    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE alert_id = v_test_alert_id
      AND alert_status = 'ACKNOWLEDGED'
      AND acknowledged_by_user_id = v_user_id
      AND acknowledged_at IS NOT NULL
      AND resolved_at IS NULL;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20864, 'Acknowledgment details differ.');
    END IF;

    pkg_operator_alerts.set_alert_status(v_test_alert_id, 'RESOLVED');

    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE alert_id = v_test_alert_id
      AND alert_status = 'RESOLVED'
      AND acknowledged_by_user_id = v_user_id
      AND acknowledged_at IS NOT NULL
      AND resolved_at IS NOT NULL;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20865, 'Resolution details differ.');
    END IF;

    pkg_operator_alerts.set_alert_status(v_test_alert_id, 'NEW');

    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE alert_id = v_test_alert_id
      AND alert_status = 'NEW'
      AND acknowledged_by_user_id IS NULL
      AND acknowledged_at IS NULL
      AND resolved_at IS NULL;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20866, 'Reopened alert details differ.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Operator acknowledged, resolved and reopened a temporary alert'
    );

    -- 3. Confirm the three status changes were recorded.
    SELECT
        COUNT(*),
        COUNT(CASE
            WHEN user_id = v_user_id
             AND db_username = SYS_CONTEXT('USERENV', 'SESSION_USER')
             AND action_at IS NOT NULL
             AND (
                 (
                     DBMS_LOB.SUBSTR(old_values, 100, 1) = 'ALERT_STATUS=NEW'
                     AND DBMS_LOB.SUBSTR(new_values, 100, 1) =
                         'ALERT_STATUS=ACKNOWLEDGED'
                 )
                 OR
                 (
                     DBMS_LOB.SUBSTR(old_values, 100, 1) =
                         'ALERT_STATUS=ACKNOWLEDGED'
                     AND DBMS_LOB.SUBSTR(new_values, 100, 1) =
                         'ALERT_STATUS=RESOLVED'
                 )
                 OR
                 (
                     DBMS_LOB.SUBSTR(old_values, 100, 1) =
                         'ALERT_STATUS=RESOLVED'
                     AND DBMS_LOB.SUBSTR(new_values, 100, 1) =
                         'ALERT_STATUS=NEW'
                 )
             )
            THEN 1
        END)
    INTO v_count, v_matching
    FROM audit_log
    WHERE action_type = 'ALERT_STATUS_CHANGED'
      AND table_name = 'ALERTS'
      AND record_id = TO_CHAR(v_test_alert_id);

    IF v_count <> 3 OR v_matching <> 3 THEN
        RAISE_APPLICATION_ERROR(-20867, 'Expected three matching audit entries.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Three status changes recorded the Operator and values'
    );

    -- 4. Check invalid requests.
    expect_error('MISSING RUN', -20087);
    expect_error('MISSING ALERT', -20131);
    expect_error('INVALID STATUS', -20130);

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Missing run, missing alert and invalid status rejected'
    );

    -- 5. An Analyst without the Operator role is denied.
    pkg_user_security.revoke_role(v_user_id, 'OPERATOR');
    pkg_user_security.assign_role(v_user_id, 'ANALYST');

    expect_error('REPORT', -20032);
    expect_error('STATUS', -20032);

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Analyst denied both Operator alert actions'
    );

    -- 6. An inactive account is denied.
    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');

    expect_error('REPORT', -20031);
    expect_error('STATUS', -20031);

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Inactive account denied both Operator alert actions'
    );

    ROLLBACK TO operator_alerts_test;

    -- Confirm the original mapping and saved alerts remain.
    SELECT COUNT(*)
    INTO v_count
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'))
      AND user_id = v_original_user;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20868, 'Original mapping not restored.');
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM alerts a
    JOIN demand_forecasts f ON f.forecast_id = a.forecast_id
    WHERE f.run_id = 6
      AND a.rule_id = v_rule_id;

    IF v_count <> 93 THEN
        RAISE_APPLICATION_ERROR(-20869, 'Expected 93 saved alerts.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Temporary account, mapping, alert and audit rows rolled back.'
    );
    DBMS_OUTPUT.PUT_LINE('PASS - Original mapping and 93 saved alerts remain');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO operator_alerts_test;
        RAISE;
END;
/