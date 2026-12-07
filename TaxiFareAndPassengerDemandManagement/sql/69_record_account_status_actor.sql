CREATE OR REPLACE TRIGGER trg_audit_account_status
AFTER UPDATE OF account_status ON user_accounts
FOR EACH ROW
WHEN (OLD.account_status <> NEW.account_status)
BEGIN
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
        (SELECT m.user_id
           FROM taxi_login_map m
          WHERE m.oracle_user_id =
                TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'))),
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        'ACCOUNT_STATUS_CHANGED',
        'USER_ACCOUNTS',
        TO_CHAR(:NEW.user_id),
        TO_CLOB('ACCOUNT_STATUS=' || :OLD.account_status),
        TO_CLOB('ACCOUNT_STATUS=' || :NEW.account_status)
    );
END trg_audit_account_status;
/
SHOW ERRORS TRIGGER trg_audit_account_status