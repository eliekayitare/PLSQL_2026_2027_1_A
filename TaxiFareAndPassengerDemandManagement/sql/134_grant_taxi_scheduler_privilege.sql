-- ============================================================
-- SCRIPT: 134_grant_taxi_scheduler_privilege.sql
-- PURPOSE: Allow TAXI_PROJECT to create its own scheduled jobs.
-- RUN AS: SYSTEM in XEPDB1
-- ============================================================

SET SERVEROUTPUT ON

DECLARE
    v_session_user VARCHAR2(128);
    v_container    VARCHAR2(128);
BEGIN
    v_session_user := SYS_CONTEXT('USERENV', 'SESSION_USER');
    v_container    := SYS_CONTEXT('USERENV', 'CON_NAME');

    IF v_session_user <> 'SYSTEM'
       OR v_container <> 'XEPDB1' THEN
        RAISE_APPLICATION_ERROR(
            -20201,
            'Run this script as SYSTEM in XEPDB1.'
        );
    END IF;

    EXECUTE IMMEDIATE 'GRANT CREATE JOB TO TAXI_PROJECT';

    DBMS_OUTPUT.PUT_LINE(
        'PASS - CREATE JOB granted to TAXI_PROJECT in XEPDB1.'
    );
END;
/