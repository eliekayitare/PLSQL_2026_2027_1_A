CREATE OR REPLACE PROCEDURE prc_operator_refresh_forecast_alerts (
    p_run_id IN NUMBER
)
AUTHID DEFINER
IS
    v_user_id user_accounts.user_id%TYPE;
    v_run_id  prediction_runs.run_id%TYPE;
BEGIN
    SAVEPOINT forecast_alert_refresh_start;

    -- Confirm the caller is an active Operator.
    prc_require_session_role('OPERATOR');

    SELECT user_id
    INTO v_user_id
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    -- Lock the completed run while its alerts are processed.
    BEGIN
        SELECT run_id
        INTO v_run_id
        FROM prediction_runs
        WHERE run_id = p_run_id
          AND run_status = 'COMPLETED'
        FOR UPDATE;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20087,
                'Prediction run does not exist or is not completed.'
            );
    END;

    -- Apply all active forecast rules to the run.
    prc_apply_forecast_alert_rules(v_run_id);

    -- Record who requested the refresh.
    INSERT INTO audit_log (
        audit_id,
        user_id,
        db_username,
        action_type,
        table_name,
        record_id,
        new_values
    )
    VALUES (
        seq_audit_log.NEXTVAL,
        v_user_id,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        'FORECAST_ALERT_REFRESH',
        'PREDICTION_RUNS',
        TO_CHAR(v_run_id),
        TO_CLOB('Active forecast alert rules applied')
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO forecast_alert_refresh_start;
        RAISE;
END prc_operator_refresh_forecast_alerts;
/

SHOW ERRORS PROCEDURE prc_operator_refresh_forecast_alerts