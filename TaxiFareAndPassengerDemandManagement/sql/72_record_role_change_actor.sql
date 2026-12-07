-- Record the mapped application user who changes a role assignment.

CREATE OR REPLACE TRIGGER trg_audit_role_assignment
AFTER INSERT OR UPDATE OF assignment_status
ON user_role_assignments
FOR EACH ROW
DECLARE
    v_action_type audit_log.action_type%TYPE;
    v_old_status  VARCHAR2(30);
    v_new_status  VARCHAR2(30);
BEGIN
    IF INSERTING THEN
        v_old_status := 'NONE';
        v_new_status := :NEW.assignment_status;

        IF :NEW.assignment_status = 'ACTIVE' THEN
            v_action_type := 'ROLE_ASSIGNED';
        ELSE
            v_action_type := 'ROLE_ASSIGNMENT_CREATED';
        END IF;

    ELSIF UPDATING THEN
        -- Ignore updates that leave the assignment status unchanged.
        IF :OLD.assignment_status = :NEW.assignment_status THEN
            RETURN;
        END IF;

        v_old_status := :OLD.assignment_status;
        v_new_status := :NEW.assignment_status;

        IF :NEW.assignment_status = 'REVOKED' THEN
            v_action_type := 'ROLE_REVOKED';

        ELSIF :OLD.assignment_status = 'REVOKED'
          AND :NEW.assignment_status = 'ACTIVE' THEN
            v_action_type := 'ROLE_REACTIVATED';

        ELSE
            v_action_type := 'ROLE_STATUS_CHANGED';
        END IF;
    END IF;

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
        (
            SELECT m.user_id
            FROM taxi_login_map m
            WHERE m.oracle_user_id =
                  TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'))
        ),
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        v_action_type,
        'USER_ROLE_ASSIGNMENTS',
        TO_CHAR(:NEW.user_id) || ':' || TO_CHAR(:NEW.role_id),
        TO_CLOB('ASSIGNMENT_STATUS=' || v_old_status),
        TO_CLOB('ASSIGNMENT_STATUS=' || v_new_status)
    );
END trg_audit_role_assignment;
/

SHOW ERRORS TRIGGER trg_audit_role_assignment