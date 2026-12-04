SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 0.1: Log table and sequence (kept if they already exist)
-- Purpose : makes sure REGISTRAR_LOG and REGISTRAR_LOG_SEQ exist, without touching
--           the ones built in Assignment 4
-- Rules   : R8
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- USER_TABLES and USER_SEQUENCES are checked first; EXECUTE IMMEDIATE creates an object
-- only when it is missing, so the script works on a fresh database and on yours.
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[CREATE TABLE registrar_log (
            log_id      NUMBER         PRIMARY KEY,
            action      VARCHAR2(30)   NOT NULL,
            student_id  NUMBER,
            course_id   NUMBER,
            details     VARCHAR2(400),
            logged_by   VARCHAR2(30)   DEFAULT USER,
            logged_at   DATE           DEFAULT SYSDATE,
            CONSTRAINT chk_registrar_action
                CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
        )]';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept as it is');
    END IF;

    SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept as it is');
    END IF;
END;
/

