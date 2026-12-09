-- ============================================================
-- SCRIPT: 139_schedule_trip_recycle_purge.sql
-- PURPOSE: Schedule hourly cleanup of expired recycle entries.
--
-- Run only after the recycle-bin test passes.
-- ============================================================

SET SERVEROUTPUT ON

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM user_scheduler_jobs
    WHERE job_name = 'JOB_TAXI_RECYCLE_PURGE';

    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20215,
            'Cleanup job already exists; inspect it first.'
        );
    END IF;

    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_TAXI_RECYCLE_PURGE',
        job_type        => 'PLSQL_BLOCK',

        job_action      =>
            'BEGIN
                 prc_purge_taxi_trip_recycle;
                 COMMIT;
             EXCEPTION
                 WHEN OTHERS THEN
                     ROLLBACK;
                     RAISE;
             END;',

        start_date      => SYSTIMESTAMP + INTERVAL '1' HOUR,
        repeat_interval => 'FREQ=HOURLY;INTERVAL=1',
        enabled         => TRUE,
        auto_drop       => FALSE,

        comments        =>
            'Remove expired taxi trip recycle-bin entries and record audit events.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Hourly recycle-bin cleanup job created and enabled'
    );
END;
/

COLUMN job_name FORMAT A30
COLUMN state FORMAT A15
COLUMN enabled FORMAT A8

SELECT
    job_name,
    enabled,
    state,
    repeat_interval,
    next_run_date
FROM user_scheduler_jobs
WHERE job_name = 'JOB_TAXI_RECYCLE_PURGE';