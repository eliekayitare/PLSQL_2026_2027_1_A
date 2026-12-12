-- =============================================================================
-- 99_reset.sql  --  Connect as TM to TM_PRIMARY
-- Clears run data and replicas; preserves loaded data
-- Use between experiment runs
-- =============================================================================

-- Stop all workers
BEGIN
  FOR slot IN 1..4 LOOP
    FOR worker IN 1..2 LOOP
      BEGIN
        DBMS_SCHEDULER.DISABLE('TM.TM_WORKER_'||slot||'_'||worker, TRUE);
      EXCEPTION WHEN OTHERS THEN NULL;
      END;
    END LOOP;
  END LOOP;
  BEGIN DBMS_SCHEDULER.DISABLE('TM.TM_SCALER',  TRUE); EXCEPTION WHEN OTHERS THEN NULL; END;
  BEGIN DBMS_SCHEDULER.DISABLE('TM.TM_HEALTH',  TRUE); EXCEPTION WHEN OTHERS THEN NULL; END;
END;
/

-- Clear experiment data (preserves request_log, trips_active, trips_archive, taxi_zone)
TRUNCATE TABLE scaling_decision;
TRUNCATE TABLE request_queue;
TRUNCATE TABLE replica_event;
TRUNCATE TABLE config_history;
TRUNCATE TABLE model_eval;
TRUNCATE TABLE event_log;

-- Reset run table
DELETE FROM run;
COMMIT;

-- Reset replica slots back to REMOVED
UPDATE replica SET status='REMOVED', last_heartbeat=NULL, down_since=NULL;
COMMIT;

-- Re-enable background jobs
BEGIN
  FOR slot IN 1..4 LOOP
    FOR worker IN 1..2 LOOP
      DBMS_SCHEDULER.ENABLE('TM.TM_WORKER_'||slot||'_'||worker);
    END LOOP;
  END LOOP;
  DBMS_SCHEDULER.ENABLE('TM.TM_SCALER');
  DBMS_SCHEDULER.ENABLE('TM.TM_HEALTH');
  DBMS_OUTPUT.PUT_LINE('Reset complete. Ready for next run.');
END;
/
