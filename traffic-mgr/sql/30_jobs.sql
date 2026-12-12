-- =============================================================================
-- 30_jobs.sql  --  Connect as TM to TM_PRIMARY
-- Creates all DBMS_SCHEDULER jobs (workers, health, scaler, archive, retrain)
-- Run AFTER all packages and triggers are compiled
-- =============================================================================

BEGIN
  -- ----------------------------------------------------------------
  -- Worker jobs: 2 workers per replica slot, 4 slots = 8 jobs total
  -- Each runs in a tight loop; scheduler relaunches after each call
  -- ----------------------------------------------------------------
  FOR slot IN 1..4 LOOP
    FOR worker IN 1..2 LOOP
      DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'TM_WORKER_' || slot || '_' || worker,
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN tm_router.worker_loop(' || slot || '); END;',
        repeat_interval => 'FREQ=SECONDLY;INTERVAL=1',
        enabled         => FALSE,
        auto_drop       => FALSE,
        comments        => 'Worker ' || worker || ' for replica slot ' || slot
      );
    END LOOP;
  END LOOP;

  -- ----------------------------------------------------------------
  -- Health check: ping each active replica every 10 seconds
  -- ----------------------------------------------------------------
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'TM_HEALTH',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 'BEGIN tm_router.health_check; END;',
    repeat_interval => 'FREQ=SECONDLY;INTERVAL=10',
    enabled         => FALSE,
    auto_drop       => FALSE,
    comments        => 'Pings all active replica DB links'
  );

  -- ----------------------------------------------------------------
  -- AI scaler: writes a SCALING_DECISION every 30 seconds during a run
  -- Enabled per-run by replay_loop; uses the most-recent run_id
  -- ----------------------------------------------------------------
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'TM_SCALER',
    job_type        => 'PLSQL_BLOCK',
    job_action      =>
      'DECLARE v_id NUMBER; '
      || 'BEGIN '
      || '  SELECT MAX(run_id) INTO v_id FROM run WHERE ended_at IS NULL; '
      || '  IF v_id IS NOT NULL THEN tm_ai.decide(v_id); END IF; '
      || 'END;',
    repeat_interval => 'FREQ=SECONDLY;INTERVAL=30',
    enabled         => FALSE,
    auto_drop       => FALSE,
    comments        => 'Writes scaling decisions for the active run'
  );

  -- ----------------------------------------------------------------
  -- Monthly archive job: moves old months out of TRIPS_ACTIVE
  -- ----------------------------------------------------------------
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'TM_ARCHIVE',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 'BEGIN tm_data.archive_old_months; END;',
    repeat_interval => 'FREQ=MONTHLY;BYMONTHDAY=1;BYHOUR=2;BYMINUTE=0',
    enabled         => FALSE,
    auto_drop       => FALSE,
    comments        => 'Monthly archival of old trip partitions'
  );

  -- ----------------------------------------------------------------
  -- Nightly retrain: rebuild OML model and evaluate
  -- ----------------------------------------------------------------
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'TM_RETRAIN',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 'BEGIN tm_ai.train_model; tm_ai.evaluate; END;',
    repeat_interval => 'FREQ=DAILY;BYHOUR=3;BYMINUTE=0',
    enabled         => FALSE,
    auto_drop       => FALSE,
    comments        => 'Nightly OML model rebuild and evaluation'
  );

  DBMS_OUTPUT.PUT_LINE('Jobs created: TM_WORKER_x_y (8), TM_HEALTH, TM_SCALER, TM_ARCHIVE, TM_RETRAIN');
END;
/

-- Enable the persistent jobs (not the replay job, which is per-run)
BEGIN
  DBMS_SCHEDULER.ENABLE('TM.TM_HEALTH');
  DBMS_SCHEDULER.ENABLE('TM.TM_SCALER');
  DBMS_SCHEDULER.ENABLE('TM.TM_ARCHIVE');
  DBMS_SCHEDULER.ENABLE('TM.TM_RETRAIN');
  FOR slot IN 1..4 LOOP
    FOR worker IN 1..2 LOOP
      DBMS_SCHEDULER.ENABLE('TM.TM_WORKER_' || slot || '_' || worker);
    END LOOP;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('All jobs enabled.');
END;
/
