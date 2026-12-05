SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 0.1: ENROLLMENT_AUDIT table and sequence
-- Purpose : creates the audit table filled by trigger trg_enrollments_audit
-- Rules   : R7
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The table and sequence are created only when they are missing, so the script can be
-- run again without errors. There is no foreign key to ENROLLMENTS on purpose: an audit
-- row must survive when its enrollment is deleted.
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[CREATE TABLE enrollment_audit (
            audit_id       NUMBER         PRIMARY KEY,
            enrollment_id  NUMBER,
            student_id     NUMBER,
            course_id      NUMBER,
            action         CHAR(1)        NOT NULL,
            old_status     VARCHAR2(20),
            new_status     VARCHAR2(20),
            old_score      NUMBER(5,2),
            new_score      NUMBER(5,2),
            old_grade      VARCHAR2(2),
            new_grade      VARCHAR2(2),
            changed_by     VARCHAR2(30)   DEFAULT USER,
            changed_at     TIMESTAMP      DEFAULT SYSTIMESTAMP,
            CONSTRAINT chk_enrollment_audit_action CHECK (action IN ('I', 'U', 'D'))
        )]';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept as it is');
    END IF;

    SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept as it is');
    END IF;
END;
/

