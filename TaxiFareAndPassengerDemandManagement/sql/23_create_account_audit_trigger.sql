
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 23_create_account_audit_trigger.sql
-- PURPOSE: Audit changes to application account statuses
-- DATABASE: Oracle Database 21c XE
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 1. CREATE THE AUDIT IDENTIFIER SEQUENCE
-- ============================================================

DECLARE
    v_sequence_count NUMBER;
    v_next_id NUMBER;
BEGIN

    SELECT COUNT(*)
    INTO v_sequence_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'SEQ_AUDIT_LOG';

    IF v_sequence_count = 0 THEN

        SELECT NVL(MAX(AUDIT_ID), 0) + 1
        INTO v_next_id
        FROM AUDIT_LOG;

        EXECUTE IMMEDIATE
            'CREATE SEQUENCE SEQ_AUDIT_LOG ' ||
            'START WITH ' || v_next_id || ' ' ||
            'INCREMENT BY 1 NOCACHE NOCYCLE';

        DBMS_OUTPUT.PUT_LINE(
            'SEQ_AUDIT_LOG sequence created.'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'SEQ_AUDIT_LOG already exists.'
        );

    END IF;

END;
/

-- ============================================================
-- 2. CREATE THE ACCOUNT STATUS AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_ACCOUNT_STATUS

AFTER UPDATE OF ACCOUNT_STATUS
ON USER_ACCOUNTS

FOR EACH ROW

WHEN (OLD.ACCOUNT_STATUS <> NEW.ACCOUNT_STATUS)

BEGIN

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
        'ACCOUNT_STATUS_CHANGED',
        'USER_ACCOUNTS',
        TO_CHAR(:NEW.USER_ID),
        TO_CLOB(
            'ACCOUNT_STATUS=' || :OLD.ACCOUNT_STATUS
        ),
        TO_CLOB(
            'ACCOUNT_STATUS=' || :NEW.ACCOUNT_STATUS
        )
    );

END TRG_AUDIT_ACCOUNT_STATUS;
/

-- ============================================================
-- 3. VERIFY THE TRIGGER
-- ============================================================

SELECT
    TRIGGER_NAME,
    TRIGGER_TYPE,
    TRIGGERING_EVENT,
    TABLE_NAME,
    STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME = 'TRG_AUDIT_ACCOUNT_STATUS';

-- ============================================================
-- 4. VERIFY COMPILATION STATUS
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_AUDIT_ACCOUNT_STATUS';

-- ============================================================
-- 5. CHECK FOR COMPILATION ERRORS
-- ============================================================

SELECT
    NAME,
    TYPE,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'TRG_AUDIT_ACCOUNT_STATUS'
ORDER BY SEQUENCE;
