-- Automatically manage timestamps and the acknowledging user
-- when an existing alert changes status.

CREATE OR REPLACE TRIGGER trg_alert_status_timestamps
BEFORE UPDATE OF alert_status ON alerts
FOR EACH ROW
WHEN (OLD.alert_status <> NEW.alert_status)
DECLARE
    v_user_id user_accounts.user_id%TYPE;
BEGIN
    -- Only an active Operator may change an alert status.
    prc_require_session_role('OPERATOR');

    SELECT user_id
    INTO v_user_id
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    CASE :NEW.alert_status
        WHEN 'NEW' THEN
            -- Reopening an alert clears its previous handling details.
            :NEW.acknowledged_by_user_id := NULL;
            :NEW.acknowledged_at := NULL;
            :NEW.resolved_at := NULL;

        WHEN 'ACKNOWLEDGED' THEN
            :NEW.acknowledged_by_user_id := v_user_id;
            :NEW.acknowledged_at := SYSTIMESTAMP;
            :NEW.resolved_at := NULL;

        WHEN 'RESOLVED' THEN
            :NEW.resolved_at := SYSTIMESTAMP;

        ELSE
            RAISE_APPLICATION_ERROR(
                -20130,
                'Alert status must be NEW, ACKNOWLEDGED or RESOLVED.'
            );
    END CASE;
END trg_alert_status_timestamps;
/

SHOW ERRORS TRIGGER trg_alert_status_timestamps


-- Record the actor and old/new status after a status change.

CREATE OR REPLACE TRIGGER trg_audit_alert_status
AFTER UPDATE OF alert_status ON alerts
FOR EACH ROW
WHEN (OLD.alert_status <> NEW.alert_status)
DECLARE
    v_user_id user_accounts.user_id%TYPE;
BEGIN
    SELECT user_id
    INTO v_user_id
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    INSERT INTO audit_log (
        audit_id,
        user_id,
        db_username,
        action_type,
        table_name,
        record_id,
        old_values,
        new_values
    )
    VALUES (
        seq_audit_log.NEXTVAL,
        v_user_id,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        'ALERT_STATUS_CHANGED',
        'ALERTS',
        TO_CHAR(:NEW.alert_id),
        TO_CLOB('ALERT_STATUS=' || :OLD.alert_status),
        TO_CLOB('ALERT_STATUS=' || :NEW.alert_status)
    );
END trg_audit_alert_status;
/

SHOW ERRORS TRIGGER trg_audit_alert_status