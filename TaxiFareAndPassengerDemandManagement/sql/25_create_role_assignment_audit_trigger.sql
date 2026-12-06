
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 25_create_role_assignment_audit_trigger.sql
-- PURPOSE: Automatically audit user role changes
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_ROLE_ASSIGNMENT

AFTER INSERT OR UPDATE OF ASSIGNMENT_STATUS
ON USER_ROLE_ASSIGNMENTS

FOR EACH ROW

DECLARE
    v_action_type VARCHAR2(30);
    v_old_status  VARCHAR2(30);
    v_new_status  VARCHAR2(30);

BEGIN

    -- CASE 1: A new role assignment is inserted.

    IF INSERTING THEN

        v_old_status := 'NONE';
        v_new_status := :NEW.ASSIGNMENT_STATUS;

        IF :NEW.ASSIGNMENT_STATUS = 'ACTIVE' THEN
            v_action_type := 'ROLE_ASSIGNED';
        ELSE
            v_action_type := 'ROLE_ASSIGNMENT_CREATED';
        END IF;

    -- CASE 2: An existing assignment is updated.

    ELSIF UPDATING THEN

        -- Ignore updates that do not change the status.
        IF :OLD.ASSIGNMENT_STATUS =
           :NEW.ASSIGNMENT_STATUS THEN

            RETURN;

        END IF;

        v_old_status := :OLD.ASSIGNMENT_STATUS;
        v_new_status := :NEW.ASSIGNMENT_STATUS;

        IF :NEW.ASSIGNMENT_STATUS = 'REVOKED' THEN

            v_action_type := 'ROLE_REVOKED';

        ELSIF :OLD.ASSIGNMENT_STATUS = 'REVOKED'
          AND :NEW.ASSIGNMENT_STATUS = 'ACTIVE' THEN

            v_action_type := 'ROLE_REACTIVATED';

        ELSE

            v_action_type := 'ROLE_STATUS_CHANGED';

        END IF;

    END IF;

    -- Record the action in the existing audit table.

    INSERT INTO AUDIT_LOG (
        AUDIT_ID,
        USER_ID,
        DB_USERNAME,
        ACTION_TYPE,
        TABLE_NAME,
        RECORD_ID,
        OLD_VALUES,
        NEW_VALUES
    )
    VALUES (
        SEQ_AUDIT_LOG.NEXTVAL,
        NULL,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        v_action_type,
        'USER_ROLE_ASSIGNMENTS',
        TO_CHAR(:NEW.USER_ID) || ':' ||
            TO_CHAR(:NEW.ROLE_ID),
        TO_CLOB(
            'ASSIGNMENT_STATUS=' || v_old_status
        ),
        TO_CLOB(
            'ASSIGNMENT_STATUS=' || v_new_status
        )
    );

END TRG_AUDIT_ROLE_ASSIGNMENT;
/

-- ============================================================
-- VERIFY TRIGGER COMPILATION
-- ============================================================

SELECT
    TRIGGER_NAME,
    TRIGGER_TYPE,
    TRIGGERING_EVENT,
    TABLE_NAME,
    STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME = 'TRG_AUDIT_ROLE_ASSIGNMENT';


SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_AUDIT_ROLE_ASSIGNMENT';


SELECT
    NAME,
    TYPE,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'TRG_AUDIT_ROLE_ASSIGNMENT'
ORDER BY SEQUENCE;
