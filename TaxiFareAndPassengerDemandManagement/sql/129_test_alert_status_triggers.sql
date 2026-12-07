SET SERVEROUTPUT ON

DECLARE
    v_user_id       user_accounts.user_id%TYPE;
    v_original_user user_accounts.user_id%TYPE;
    v_rule_id       alert_rules.rule_id%TYPE;
    v_alert_id      alerts.alert_id%TYPE;
    v_status        alerts.alert_status%TYPE;
    v_ack_user      alerts.acknowledged_by_user_id%TYPE;
    v_created_at    alerts.created_at%TYPE;
    v_ack_at        alerts.acknowledged_at%TYPE;
    v_saved_ack_at  alerts.acknowledged_at%TYPE;
    v_resolved_at   alerts.resolved_at%TYPE;
    v_count         NUMBER;
    v_matching      NUMBER;

    PROCEDURE expect_status_error (
        p_status   IN VARCHAR2,
        p_expected IN NUMBER
    )
    IS
    BEGIN
        BEGIN
            UPDATE alerts
            SET alert_status = p_status
            WHERE alert_id = v_alert_id;
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = p_expected THEN
                    RETURN;
                END IF;
                RAISE;
        END;

        RAISE_APPLICATION_ERROR(
            -20870, 'Status change unexpectedly succeeded.'
        );
    END expect_status_error;

BEGIN
    SAVEPOINT alert_status_test;

    -- Remember the account currently mapped to this Oracle session.
    SELECT user_id
    INTO v_original_user
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    SELECT rule_id
    INTO v_rule_id
    FROM alert_rules
    WHERE rule_name = 'HIGH_FORECAST_DAILY_PICKUPS';

    -- Create a temporary active Analyst.
    pkg_user_security.create_user(
        'alert_status_trigger_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Alert Status Test',
        'alert.status.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    UPDATE taxi_login_map
    SET user_id = v_user_id
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(-20871, 'Expected one session mapping.');
    END IF;

    -- Create a temporary alert without a forecast reference.
    v_alert_id := seq_alerts.NEXTVAL;

    INSERT INTO alerts (
        alert_id, rule_id, location_id,
        alert_message, alert_level, alert_status
    )
    VALUES (
        v_alert_id, v_rule_id, 161,
        'Temporary alert status test', 'HIGH', 'NEW'
    );

    -- 1. Analyst and inactive accounts cannot change its status.
    expect_status_error('ACKNOWLEDGED', -20032);

    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');
    expect_status_error('ACKNOWLEDGED', -20031);

    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE alert_id = v_alert_id
      AND alert_status = 'NEW'
      AND acknowledged_at IS NULL
      AND acknowledged_by_user_id IS NULL
      AND resolved_at IS NULL;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20872, 'Denied call changed the alert.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Analyst and inactive account denied status changes'
    );

    -- Give the temporary account the Operator role.
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');
    pkg_user_security.revoke_role(v_user_id, 'ANALYST');
    pkg_user_security.assign_role(v_user_id, 'OPERATOR');

    -- 2. An invalid status receives a clear error.
    expect_status_error('INVALID', -20130);

    DBMS_OUTPUT.PUT_LINE('PASS - Invalid alert status rejected');

    -- 3. Acknowledgment records the Operator and timestamp.
    UPDATE alerts
    SET alert_status = 'ACKNOWLEDGED'
    WHERE alert_id = v_alert_id;

    SELECT alert_status, acknowledged_by_user_id,
           created_at, acknowledged_at, resolved_at
    INTO v_status, v_ack_user, v_created_at, v_ack_at, v_resolved_at
    FROM alerts
    WHERE alert_id = v_alert_id;

    IF v_status <> 'ACKNOWLEDGED'
       OR v_ack_user IS NULL OR v_ack_user <> v_user_id
       OR v_ack_at IS NULL OR v_ack_at < v_created_at
       OR v_resolved_at IS NOT NULL THEN
        RAISE_APPLICATION_ERROR(-20873, 'Acknowledgment details differ.');
    END IF;

    v_saved_ack_at := v_ack_at;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Acknowledgment recorded the Operator and timestamp'
    );

    -- 4. Resolution records a timestamp and keeps acknowledgment details.
    UPDATE alerts
    SET alert_status = 'RESOLVED'
    WHERE alert_id = v_alert_id;

    SELECT alert_status, acknowledged_by_user_id,
           acknowledged_at, resolved_at
    INTO v_status, v_ack_user, v_ack_at, v_resolved_at
    FROM alerts
    WHERE alert_id = v_alert_id;

    IF v_status <> 'RESOLVED'
       OR v_ack_user IS NULL OR v_ack_user <> v_user_id
       OR v_ack_at IS NULL OR v_ack_at <> v_saved_ack_at
       OR v_resolved_at IS NULL OR v_resolved_at < v_ack_at THEN
        RAISE_APPLICATION_ERROR(-20874, 'Resolution details differ.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Resolution timestamp recorded and acknowledgment retained'
    );

    -- 5. Reopening clears the previous handling details.
    UPDATE alerts
    SET alert_status = 'NEW'
    WHERE alert_id = v_alert_id;

    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE alert_id = v_alert_id
      AND alert_status = 'NEW'
      AND acknowledged_by_user_id IS NULL
      AND acknowledged_at IS NULL
      AND resolved_at IS NULL;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20875, 'Reopened alert details differ.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Reopening cleared the previous handling details'
    );

    -- 6. Verify the three status changes in the audit history.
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
      AND record_id = TO_CHAR(v_alert_id);

    IF v_count <> 3 OR v_matching <> 3 THEN
        RAISE_APPLICATION_ERROR(-20876, 'Expected three matching audit entries.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - All three status changes recorded the Operator and values'
    );

    ROLLBACK TO alert_status_test;

    -- Confirm the original session mapping was restored.
    SELECT COUNT(*)
    INTO v_count
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'))
      AND user_id = v_original_user;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20877, 'Original session mapping not restored.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Temporary account, mapping, alert and audit rows rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO alert_status_test;
        RAISE;
END;
/