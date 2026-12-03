-- =====================================================================
-- ColdChain Watch - Phase 4, Part C: immutable audit history (Rule 6)
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
--
-- Every important change writes ONE line to AUDIT_LOG:
--   who (the APPLICATION user, from pkg_security.current_user_id), what action,
--   which table and record, the OLD value, the NEW value, and when.
--
--   trg_batches_audit  : REGISTER_BATCH, HANDOVER, CLOSE_BATCH, CLOSE_SPOILED, FLAG_SPOILED
--   trg_alerts_audit   : ALERT_CREATED
--   trg_produce_audit  : UPDATE_LIMIT        (threshold changes)
--   trg_users_audit    : CREATE_USER, ACTIVATE_USER, DEACTIVATE_USER
--   trg_audit_immutable: nobody can UPDATE or DELETE a line of the history
-- =====================================================================

CREATE OR REPLACE TRIGGER trg_batches_audit
AFTER INSERT OR UPDATE OF status, current_custodian_id, is_spoiled ON batches
FOR EACH ROW
DECLARE
  v_action audit_log.action%TYPE;
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.current_user_id, 'REGISTER_BATCH', 'BATCHES', :NEW.batch_id, NULL,
            'status=' || :NEW.status || '; custodian=' || :NEW.current_custodian_id);
  ELSE
    IF :OLD.status <> :NEW.status OR :OLD.current_custodian_id <> :NEW.current_custodian_id THEN
      v_action := CASE
                    WHEN :NEW.status = 'CLOSED'      THEN 'CLOSE_BATCH'
                    WHEN :NEW.status = 'SPOILED'     THEN 'CLOSE_SPOILED'
                    WHEN :OLD.status <> :NEW.status  THEN 'HANDOVER'
                    ELSE                                  'CUSTODY_CHANGE'
                  END;
      INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
      VALUES (pkg_security.current_user_id, v_action, 'BATCHES', :NEW.batch_id,
              'status=' || :OLD.status || '; custodian=' || :OLD.current_custodian_id,
              'status=' || :NEW.status || '; custodian=' || :NEW.current_custodian_id);
    END IF;

    IF :OLD.is_spoiled <> :NEW.is_spoiled THEN
      INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
      VALUES (pkg_security.current_user_id, 'FLAG_SPOILED', 'BATCHES', :NEW.batch_id,
              'is_spoiled=' || :OLD.is_spoiled, 'is_spoiled=' || :NEW.is_spoiled);
    END IF;
  END IF;
END trg_batches_audit;
/

CREATE OR REPLACE TRIGGER trg_alerts_audit
AFTER INSERT ON alerts
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_security.current_user_id, 'ALERT_CREATED', 'ALERTS', :NEW.alert_id, NULL,
          :NEW.alert_type || ' (batch ' || :NEW.batch_id || ')');
END trg_alerts_audit;
/

CREATE OR REPLACE TRIGGER trg_produce_audit
AFTER UPDATE OF max_temp_c ON produce_types
FOR EACH ROW
WHEN (OLD.max_temp_c <> NEW.max_temp_c)
BEGIN
  INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_security.current_user_id, 'UPDATE_LIMIT', 'PRODUCE_TYPES', :NEW.produce_id,
          :OLD.produce_name || ' max=' || :OLD.max_temp_c,
          :NEW.produce_name || ' max=' || :NEW.max_temp_c);
END trg_produce_audit;
/

CREATE OR REPLACE TRIGGER trg_users_audit
AFTER INSERT OR UPDATE OF is_active ON app_users
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.current_user_id, 'CREATE_USER', 'APP_USERS', :NEW.user_id, NULL,
            :NEW.username || ' active=' || :NEW.is_active);
  ELSIF :OLD.is_active <> :NEW.is_active THEN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.current_user_id,
            CASE :NEW.is_active WHEN 'Y' THEN 'ACTIVATE_USER' ELSE 'DEACTIVATE_USER' END,
            'APP_USERS', :NEW.user_id,
            'active=' || :OLD.is_active, 'active=' || :NEW.is_active);
  END IF;
END trg_users_audit;
/

-- Rule 6: the history can never be edited or erased
CREATE OR REPLACE TRIGGER trg_audit_immutable
BEFORE UPDATE OR DELETE ON audit_log
BEGIN
  RAISE_APPLICATION_ERROR(-20090, 'Audit history cannot be changed or deleted.');
END trg_audit_immutable;
/
