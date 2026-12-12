-- 05_triggers.sql
-- triggers. the automatic ones:
--  trg_obs_floors       -> estimates floors from height (3m per floor)
--  trg_obs_stats        -> keeps sector_stats totals updated
--  trg_obs_highrise     -> alert when a high rise / 30m+ building is added
--  trg_insp_status      -> inspection result changes building status
--  trg_users_keep_admin -> cant remove the last active admin
--  trg_pred_growth      -> warning if a sector forecast grows 25% or more
-- then the history ones (trg_aud_*) that write to audit_log.
-- during the big load g_bulk_mode is TRUE so they skip, otherwise
-- loading 200k+ rows would take forever and fill audit_log.

-- estimated floors from height
CREATE OR REPLACE TRIGGER trg_obs_floors
BEFORE INSERT OR UPDATE OF height_m ON building_observations
FOR EACH ROW
BEGIN
  IF :NEW.height_m IS NULL THEN
    :NEW.est_floors := NULL;
  ELSE
    :NEW.est_floors := GREATEST(1, ROUND(:NEW.height_m / 3));
  END IF;
END;
/

-- sector totals. multistorey = type 5/6 or 3+ floors
CREATE OR REPLACE TRIGGER trg_obs_stats
AFTER INSERT OR DELETE OR UPDATE OF type_code, height_m ON building_observations
FOR EACH ROW
DECLARE
  v_sector  buildings.sector_id%TYPE;
  v_area    buildings.area_m2%TYPE;

  PROCEDURE apply_change(p_period NUMBER, p_sign NUMBER, p_type NUMBER, p_floors NUMBER) IS
    v_multi NUMBER := CASE WHEN p_type IN (5,6) OR NVL(p_floors,0) >= 3 THEN 1 ELSE 0 END;
  BEGIN
    MERGE INTO sector_stats s
    USING (SELECT v_sector AS sector_id, p_period AS period_id FROM dual) d
       ON (s.sector_id = d.sector_id AND s.period_id = d.period_id)
    WHEN MATCHED THEN UPDATE SET
         s.building_count    = s.building_count    + p_sign,
         s.total_area_m2     = s.total_area_m2     + p_sign * v_area,
         s.multistorey_count = s.multistorey_count + p_sign * v_multi,
         s.last_updated      = SYSDATE
    WHEN NOT MATCHED THEN INSERT (sector_id, period_id, building_count, total_area_m2, multistorey_count)
         VALUES (d.sector_id, d.period_id, GREATEST(p_sign,0),
                 GREATEST(p_sign * v_area,0), GREATEST(p_sign * v_multi,0));
  END apply_change;
BEGIN
  IF kb_sec_pkg.g_bulk_mode THEN
    RETURN;
  END IF;

  SELECT sector_id, area_m2 INTO v_sector, v_area
    FROM buildings
   WHERE building_id = NVL(:NEW.building_id, :OLD.building_id);

  IF DELETING OR UPDATING THEN
    apply_change(:OLD.period_id, -1, :OLD.type_code, :OLD.est_floors);
  END IF;
  IF INSERTING OR UPDATING THEN
    apply_change(:NEW.period_id, 1, :NEW.type_code, :NEW.est_floors);
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    NULL;  -- building already deleted
END;
/

-- high rise alert
CREATE OR REPLACE TRIGGER trg_obs_highrise
AFTER INSERT OR UPDATE OF type_code, height_m ON building_observations
FOR EACH ROW
WHEN (NEW.type_code = 6 OR NEW.height_m >= 30)
DECLARE
  v_sector buildings.sector_id%TYPE;
BEGIN
  IF kb_sec_pkg.g_bulk_mode THEN
    RETURN;
  END IF;
  SELECT sector_id INTO v_sector FROM buildings WHERE building_id = :NEW.building_id;

  INSERT INTO alerts (alert_type, sector_id, building_id, message)
  VALUES ('HIGH_RISE', v_sector, :NEW.building_id,
          'High-rise recorded: building ' || :NEW.building_id ||
          ', height ' || NVL(TO_CHAR(:NEW.height_m), 'unknown') ||
          ' m. Check permits and services (water, roads, fire access).');
END;
/

-- inspection -> building status
CREATE OR REPLACE TRIGGER trg_insp_status
AFTER INSERT ON inspections
FOR EACH ROW
DECLARE
  v_sector buildings.sector_id%TYPE;
BEGIN
  UPDATE buildings
     SET status = CASE :NEW.result
                    WHEN 'DEMOLISHED'         THEN 'DEMOLISHED'
                    WHEN 'UNDER_CONSTRUCTION' THEN 'UNDER_CONSTRUCTION'
                    ELSE 'ACTIVE'
                  END,
         last_inspected = :NEW.inspection_date
   WHERE building_id = :NEW.building_id
  RETURNING sector_id INTO v_sector;

  IF :NEW.result = 'DEMOLISHED' THEN
    INSERT INTO alerts (alert_type, sector_id, building_id, message)
    VALUES ('DEMOLITION', v_sector, :NEW.building_id,
            'Building ' || :NEW.building_id || ' was found demolished during inspection.');
  END IF;
END;
/

-- at least one active admin. statement level trigger so i can count app_users (no mutating error)
CREATE OR REPLACE TRIGGER trg_users_keep_admin
AFTER UPDATE OF is_active, role_id OR DELETE ON app_users
DECLARE
  v_admins NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_admins
    FROM app_users
   WHERE role_id = 1 AND is_active = 'Y';

  IF v_admins = 0 THEN
    RAISE_APPLICATION_ERROR(-20016,
      'Rule broken: the system must keep at least one active ADMIN account.');
  END IF;
END;
/

-- growth warning from forecast
CREATE OR REPLACE TRIGGER trg_pred_growth
AFTER INSERT ON predictions
FOR EACH ROW
WHEN (NEW.method = 'LINEAR' AND NEW.base_count_2015 > 0)
DECLARE
  v_growth  NUMBER;
  v_name    sectors.sector_name%TYPE;
BEGIN
  v_growth := (:NEW.predicted_count - :NEW.base_count_2015) / :NEW.base_count_2015 * 100;
  IF v_growth >= 25 THEN
    SELECT sector_name INTO v_name FROM sectors WHERE sector_id = :NEW.sector_id;
    INSERT INTO alerts (alert_type, sector_id, message)
    VALUES ('GROWTH_WARNING', :NEW.sector_id,
            'Sector ' || v_name || ' is forecast to grow ' || ROUND(v_growth) ||
            '% by ' || :NEW.target_year || ' (' || :NEW.base_count_2015 || ' -> ' ||
            :NEW.predicted_count || ' buildings). Plan housing, roads and services.');
  END IF;
END;
/

-- who/when updated
CREATE OR REPLACE TRIGGER trg_buildings_stamp
BEFORE UPDATE ON buildings
FOR EACH ROW
BEGIN
  :NEW.updated_at := SYSDATE;
  :NEW.updated_by := kb_sec_pkg.current_actor;
END;
/

-- history triggers
CREATE OR REPLACE TRIGGER trg_aud_buildings
AFTER INSERT OR UPDATE OR DELETE ON buildings
FOR EACH ROW
DECLARE
  v_action VARCHAR2(10);
  v_old    VARCHAR2(4000);
  v_new    VARCHAR2(4000);
BEGIN
  IF kb_sec_pkg.g_bulk_mode THEN
    RETURN;
  END IF;
  IF INSERTING THEN
    v_action := 'INSERT';
  ELSIF UPDATING THEN
    v_action := 'UPDATE';
  ELSE
    v_action := 'DELETE';
  END IF;
  IF NOT INSERTING THEN
    v_old := 'sector=' || :OLD.sector_id || '; area=' || :OLD.area_m2 ||
             '; status=' || :OLD.status;
  END IF;
  IF NOT DELETING THEN
    v_new := 'sector=' || :NEW.sector_id || '; area=' || :NEW.area_m2 ||
             '; status=' || :NEW.status;
  END IF;
  INSERT INTO audit_log (table_name, record_id, action, old_value, new_value, changed_by)
  VALUES ('BUILDINGS', TO_CHAR(NVL(:NEW.building_id, :OLD.building_id)),
          v_action, v_old, v_new, kb_sec_pkg.current_actor);
END;
/

CREATE OR REPLACE TRIGGER trg_aud_observations
AFTER INSERT OR UPDATE OR DELETE ON building_observations
FOR EACH ROW
DECLARE
  v_action VARCHAR2(10);
  v_old    VARCHAR2(4000);
  v_new    VARCHAR2(4000);
BEGIN
  IF kb_sec_pkg.g_bulk_mode THEN
    RETURN;
  END IF;
  IF INSERTING THEN
    v_action := 'INSERT';
  ELSIF UPDATING THEN
    v_action := 'UPDATE';
  ELSE
    v_action := 'DELETE';
  END IF;
  IF NOT INSERTING THEN
    v_old := 'building=' || :OLD.building_id || '; period=' || :OLD.period_id ||
             '; type=' || :OLD.type_code || '; height=' || :OLD.height_m;
  END IF;
  IF NOT DELETING THEN
    v_new := 'building=' || :NEW.building_id || '; period=' || :NEW.period_id ||
             '; type=' || :NEW.type_code || '; height=' || :NEW.height_m ||
             '; source=' || :NEW.source;
  END IF;
  INSERT INTO audit_log (table_name, record_id, action, old_value, new_value, changed_by)
  VALUES ('BUILDING_OBSERVATIONS', TO_CHAR(NVL(:NEW.obs_id, :OLD.obs_id)),
          v_action, v_old, v_new, kb_sec_pkg.current_actor);
END;
/

CREATE OR REPLACE TRIGGER trg_aud_users
AFTER INSERT OR UPDATE OR DELETE ON app_users
FOR EACH ROW
DECLARE
  v_action VARCHAR2(10);
  v_old    VARCHAR2(4000);
  v_new    VARCHAR2(4000);
BEGIN
  IF INSERTING THEN
    v_action := 'INSERT';
  ELSIF UPDATING THEN
    v_action := 'UPDATE';
  ELSE
    v_action := 'DELETE';
  END IF;
  IF NOT INSERTING THEN
    v_old := 'user=' || :OLD.username || '; role=' || :OLD.role_id ||
             '; sector=' || :OLD.sector_id || '; active=' || :OLD.is_active;
  END IF;
  IF NOT DELETING THEN
    v_new := 'user=' || :NEW.username || '; role=' || :NEW.role_id ||
             '; sector=' || :NEW.sector_id || '; active=' || :NEW.is_active;
  END IF;
  INSERT INTO audit_log (table_name, record_id, action, old_value, new_value, changed_by)
  VALUES ('APP_USERS', TO_CHAR(NVL(:NEW.user_id, :OLD.user_id)),
          v_action, v_old, v_new, kb_sec_pkg.current_actor);
END;
/

CREATE OR REPLACE TRIGGER trg_aud_inspections
AFTER INSERT ON inspections
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, record_id, action, old_value, new_value, changed_by)
  VALUES ('INSPECTIONS', TO_CHAR(:NEW.inspection_id), 'INSERT', NULL,
          'building=' || :NEW.building_id || '; result=' || :NEW.result ||
          '; notes=' || SUBSTR(:NEW.notes, 1, 200),
          kb_sec_pkg.current_actor);
END;
/
