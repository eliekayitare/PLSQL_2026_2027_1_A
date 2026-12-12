-- =============================================================================
-- 20_triggers.sql  --  Connect as TM to TM_PRIMARY
-- Four triggers covering: request timing, replica audit, scaling safety,
--                         config validation & history
-- =============================================================================

-- ---------------------------------------------------------------------------
-- TRG_REQUEST_TIMING
-- Maintains wait_ms, service_ms, retries on REQUEST_QUEUE transitions
-- ---------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_request_timing
  BEFORE UPDATE OF status ON request_queue
  FOR EACH ROW
DECLARE
  v_wait_ms NUMBER;
BEGIN
  CASE :NEW.status
    WHEN 'RUNNING' THEN
      :NEW.started_at := SYSTIMESTAMP;
      :NEW.wait_ms    := ROUND(
        (CAST(SYSTIMESTAMP AS DATE) - CAST(:OLD.arrived_at AS DATE)) * 86400000);

    WHEN 'DONE' THEN
      :NEW.finished_at := SYSTIMESTAMP;
      :NEW.service_ms  := ROUND(
        (CAST(SYSTIMESTAMP AS DATE) - CAST(:OLD.started_at AS DATE)) * 86400000);

    WHEN 'QUEUED' THEN
      -- Re-queued after failure: increment retry counter
      IF :OLD.status IN ('RUNNING','QUEUED') THEN
        :NEW.retries   := NVL(:OLD.retries,0) + 1;
        :NEW.started_at := NULL;
      END IF;
    ELSE NULL;
  END CASE;
END trg_request_timing;
/

-- ---------------------------------------------------------------------------
-- TRG_REPLICA_AUDIT
-- Records every replica status change in REPLICA_EVENT; sets down_since
-- ---------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_replica_audit
  BEFORE UPDATE OF status ON replica
  FOR EACH ROW
  WHEN (NEW.status != OLD.status)
DECLARE
  PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
  INSERT INTO replica_event(replica_id, old_status, new_status)
  VALUES (:NEW.replica_id, :OLD.status, :NEW.status);

  IF :NEW.status = 'DOWN' AND :OLD.status != 'DOWN' THEN
    :NEW.down_since := SYSTIMESTAMP;
  ELSIF :NEW.status = 'ACTIVE' THEN
    :NEW.down_since := NULL;
  END IF;

  COMMIT;
END trg_replica_audit;
/

-- ---------------------------------------------------------------------------
-- TRG_SCALING_GUARD
-- Clamps desired_replicas within configured bounds; limits step size;
-- stamps decided_at; raises alert when extreme scaling is requested
-- ---------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_scaling_guard
  BEFORE INSERT ON scaling_decision
  FOR EACH ROW
DECLARE
  v_min  NUMBER := tm_param('MIN_REPLICAS');
  v_max  NUMBER := tm_param('MAX_REPLICAS');
  v_step NUMBER;
BEGIN
  -- Clamp to configured bounds
  :NEW.desired_replicas := LEAST(v_max, GREATEST(v_min, :NEW.desired_replicas));

  -- Limit scale-up to +2 and scale-down to -1 per decision during a run.
  -- Operator resets (run_id IS NULL) return straight to baseline.
  IF :NEW.run_id IS NOT NULL THEN
    v_step := :NEW.desired_replicas - :NEW.current_replicas;
    IF v_step >  2 THEN :NEW.desired_replicas := :NEW.current_replicas + 2; END IF;
    IF v_step < -1 THEN :NEW.desired_replicas := :NEW.current_replicas - 1; END IF;
  END IF;

  :NEW.decided_at := SYSTIMESTAMP;

  -- Alert when scaling up to maximum
  IF :NEW.desired_replicas = v_max AND :NEW.current_replicas < v_max THEN
    tm_log('TRG_SCALING_GUARD',
      'ALERT: scaling to max replicas ('||v_max||') at '
      ||TO_CHAR(SYSTIMESTAMP,'YYYY-MM-DD HH24:MI:SS'), 'WARN');
  END IF;
END trg_scaling_guard;
/

-- ---------------------------------------------------------------------------
-- TRG_CONFIG_GUARD
-- Validates CONFIG updates (business-rule consistency check);
-- records every change in CONFIG_HISTORY; rejects invalid values
-- ---------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_config_guard
  BEFORE UPDATE ON config
  FOR EACH ROW
DECLARE
  PRAGMA AUTONOMOUS_TRANSACTION;
  e_bad_config EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_bad_config, -20004);
BEGIN
  -- Validate cross-field business rules
  IF :NEW.name = 'MIN_REPLICAS' AND :NEW.num_value > tm_param('MAX_REPLICAS') THEN
    RAISE_APPLICATION_ERROR(-20004,
      'MIN_REPLICAS ('||:NEW.num_value||') cannot exceed MAX_REPLICAS');
  END IF;

  IF :NEW.name = 'MAX_REPLICAS' AND :NEW.num_value < tm_param('MIN_REPLICAS') THEN
    RAISE_APPLICATION_ERROR(-20004,
      'MAX_REPLICAS ('||:NEW.num_value||') cannot be less than MIN_REPLICAS');
  END IF;

  IF :NEW.name = 'CAPACITY_RPM' AND NVL(:NEW.num_value,0) <= 0 THEN
    RAISE_APPLICATION_ERROR(-20004, 'CAPACITY_RPM must be positive');
  END IF;

  IF :NEW.name = 'HEADROOM' AND (:NEW.num_value < 0 OR :NEW.num_value > 1) THEN
    RAISE_APPLICATION_ERROR(-20004, 'HEADROOM must be between 0 and 1');
  END IF;

  -- Write to history (autonomous so it persists even if the outer txn rolls back)
  INSERT INTO config_history(name, old_num, new_num, old_str, new_str)
  VALUES (:NEW.name, :OLD.num_value, :NEW.num_value, :OLD.str_value, :NEW.str_value);
  COMMIT;
END trg_config_guard;
/
