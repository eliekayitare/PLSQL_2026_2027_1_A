-- Creates the triggers that block bad changes, set statuses, calculate yield, create drop alerts and write every important change to change_history.

CREATE OR REPLACE TRIGGER trg_prod_block
BEFORE INSERT OR UPDATE ON production_records
FOR EACH ROW
DECLARE
  v_values_changed BOOLEAN;
BEGIN
  IF :NEW.area_harvested < 0 OR :NEW.production < 0 OR :NEW.stocks < 0 THEN
    RAISE_APPLICATION_ERROR(pkg_rules.c_err_rule1, 'Rule 1: area, production and stocks cannot be negative');
  END IF;

  IF INSERTING THEN
    pkg_rules.check_access(:NEW.created_by, 'ADD_RECORD');
  ELSE
    v_values_changed := NVL(:NEW.area_harvested, -1) <> NVL(:OLD.area_harvested, -1)
                     OR NVL(:NEW.production, -1)     <> NVL(:OLD.production, -1)
                     OR NVL(:NEW.stocks, -1)         <> NVL(:OLD.stocks, -1);

    IF :NEW.status = 'APPROVED' AND :OLD.status <> 'APPROVED' THEN
      pkg_rules.check_access(:NEW.approved_by, 'APPROVE_RECORD');
    ELSIF v_values_changed AND :NEW.updated_by IS NOT NULL THEN
      pkg_rules.check_access(:NEW.updated_by, 'UPDATE_RECORD');
    ELSIF v_values_changed THEN
      pkg_rules.check_access(:NEW.created_by, 'ADD_RECORD');
    END IF;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_prod_status
BEFORE INSERT OR UPDATE ON production_records
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    :NEW.status      := 'PENDING_REVIEW';
    :NEW.approved_by := NULL;
    :NEW.approved_at := NULL;
  ELSIF NVL(:NEW.area_harvested, -1) <> NVL(:OLD.area_harvested, -1)
     OR NVL(:NEW.production, -1)     <> NVL(:OLD.production, -1)
     OR NVL(:NEW.stocks, -1)         <> NVL(:OLD.stocks, -1) THEN
    :NEW.status      := 'PENDING_REVIEW';
    :NEW.approved_by := NULL;
    :NEW.approved_at := NULL;
  ELSIF :NEW.status = 'APPROVED' AND :OLD.status <> 'APPROVED' THEN
    :NEW.approved_at := SYSTIMESTAMP;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_alerts_status
BEFORE UPDATE OF action_note, closed_by ON alerts
FOR EACH ROW
BEGIN
  IF :OLD.status = 'OPEN' AND :NEW.action_note IS NOT NULL AND :NEW.closed_by IS NOT NULL THEN
    :NEW.status    := 'CLOSED';
    :NEW.closed_at := SYSTIMESTAMP;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_prod_yield
BEFORE INSERT OR UPDATE OF area_harvested, production ON production_records
FOR EACH ROW
BEGIN
  IF :NEW.area_harvested > 0 AND :NEW.production IS NOT NULL THEN
    :NEW.yield := ROUND(:NEW.production / :NEW.area_harvested, 4);
  ELSE
    :NEW.yield := NULL;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_prod_alerts
FOR INSERT OR UPDATE OF area_harvested, production, stocks ON production_records
COMPOUND TRIGGER

  TYPE t_ids IS TABLE OF production_records.record_id%TYPE;
  g_ids t_ids := t_ids();

  AFTER EACH ROW IS
  BEGIN
    g_ids.EXTEND;
    g_ids(g_ids.LAST) := :NEW.record_id;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_ids.COUNT LOOP
      pkg_alerts.check_record(g_ids(i));
    END LOOP;
    g_ids.DELETE;
  END AFTER STATEMENT;

END trg_prod_alerts;
/

CREATE OR REPLACE TRIGGER trg_prod_history
AFTER INSERT OR UPDATE OR DELETE ON production_records
FOR EACH ROW
DECLARE
  v_action change_history.action%TYPE;
  v_old    change_history.old_value%TYPE;
  v_new    change_history.new_value%TYPE;
BEGIN
  IF INSERTING THEN
    v_action := 'INSERT';
  ELSIF DELETING THEN
    v_action := 'DELETE';
  ELSIF :NEW.status = 'APPROVED' AND :OLD.status <> 'APPROVED' THEN
    v_action := 'APPROVE';
  ELSE
    v_action := 'UPDATE';
  END IF;

  IF NOT INSERTING THEN
    v_old := 'area=' || :OLD.area_harvested || '; production=' || :OLD.production
          || '; yield=' || :OLD.yield || '; stocks=' || :OLD.stocks || '; status=' || :OLD.status;
  END IF;

  IF NOT DELETING THEN
    v_new := 'area=' || :NEW.area_harvested || '; production=' || :NEW.production
          || '; yield=' || :NEW.yield || '; stocks=' || :NEW.stocks || '; status=' || :NEW.status;
  END IF;

  INSERT INTO change_history (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_rules.g_user_id, v_action, 'PRODUCTION_RECORDS',
          NVL(:NEW.record_id, :OLD.record_id), v_old, v_new);
END;
/

CREATE OR REPLACE TRIGGER trg_users_history
AFTER INSERT OR UPDATE ON users
FOR EACH ROW
DECLARE
  v_action change_history.action%TYPE;
  v_old    change_history.old_value%TYPE;
BEGIN
  IF INSERTING THEN
    v_action := 'INSERT';
  ELSIF :NEW.status <> :OLD.status THEN
    v_action := CASE :NEW.status WHEN 'ACTIVE' THEN 'ACTIVATE' ELSE 'DEACTIVATE' END;
  ELSE
    v_action := 'UPDATE';
  END IF;

  IF UPDATING THEN
    v_old := 'username=' || :OLD.username || '; role_id=' || :OLD.role_id || '; status=' || :OLD.status;
  END IF;

  INSERT INTO change_history (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_rules.g_user_id, v_action, 'USERS', :NEW.user_id, v_old,
          'username=' || :NEW.username || '; role_id=' || :NEW.role_id || '; status=' || :NEW.status);
END;
/

CREATE OR REPLACE TRIGGER trg_alerts_history
AFTER INSERT OR UPDATE ON alerts
FOR EACH ROW
DECLARE
  v_action change_history.action%TYPE;
  v_old    change_history.old_value%TYPE;
BEGIN
  IF INSERTING THEN
    v_action := 'INSERT';
  ELSIF :NEW.status = 'CLOSED' AND :OLD.status = 'OPEN' THEN
    v_action := 'CLOSE';
  ELSE
    v_action := 'UPDATE';
  END IF;

  IF UPDATING THEN
    v_old := 'status=' || :OLD.status || '; note=' || :OLD.action_note;
  END IF;

  INSERT INTO change_history (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_rules.g_user_id, v_action, 'ALERTS', :NEW.alert_id, v_old,
          SUBSTR('status=' || :NEW.status || '; measure=' || :NEW.measure || '; drop_pct=' || :NEW.drop_pct
                 || '; note=' || :NEW.action_note, 1, 4000));
END;
/

CREATE OR REPLACE TRIGGER trg_settings_history
AFTER INSERT OR UPDATE ON alert_settings
FOR EACH ROW
DECLARE
  v_old change_history.old_value%TYPE;
BEGIN
  IF UPDATING THEN
    v_old := 'drop=' || :OLD.drop_threshold_pct || '; gap=' || :OLD.forecast_gap_pct;
  END IF;

  INSERT INTO change_history (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (NVL(pkg_rules.g_user_id, :NEW.updated_by), 'SET_THRESHOLD', 'ALERT_SETTINGS', :NEW.setting_id,
          v_old, 'drop=' || :NEW.drop_threshold_pct || '; gap=' || :NEW.forecast_gap_pct);
END;
/

SHOW ERRORS
