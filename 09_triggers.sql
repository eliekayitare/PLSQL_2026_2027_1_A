-- 09_triggers.sql

-- Trigger 1: Auto-generate Alert on heavy rainfall (Rule 4)
CREATE OR REPLACE TRIGGER trg_rainfall_alert
AFTER INSERT ON rainfall_readings
FOR EACH ROW
BEGIN
    -- if rainfall > 100mm, create a Warning alert
    IF :NEW.rainfall_mm > 100 THEN
        INSERT INTO alerts (district_id, alert_date, alert_level, reason)
        VALUES (:NEW.district_id, :NEW.reading_date, 'Warning', 'Rainfall exceeded 100mm threshold');
    END IF;
END;
/

-- Trigger 2: Audit User Inactivation
CREATE OR REPLACE TRIGGER trg_audit_user_inactive
AFTER UPDATE OF is_active ON users
FOR EACH ROW
WHEN (OLD.is_active = 'Y' AND NEW.is_active = 'N')
BEGIN
    INSERT INTO audit_log (table_name, action_type, record_id, changed_by, old_value, new_value)
    VALUES ('USERS', 'UPDATE', :NEW.user_id, 'SYSTEM_ADMIN', 'Y', 'N');
END;
/

-- Trigger 3: Audit Alert Acknowledgement
CREATE OR REPLACE TRIGGER trg_audit_alert_ack
AFTER UPDATE OF is_acknowledged ON alerts
FOR EACH ROW
WHEN (OLD.is_acknowledged = 'N' AND NEW.is_acknowledged = 'Y')
DECLARE
    v_username VARCHAR2(50);
BEGIN
    SELECT username INTO v_username FROM users WHERE user_id = :NEW.acknowledged_by;
    
    INSERT INTO audit_log (table_name, action_type, record_id, changed_by, old_value, new_value)
    VALUES ('ALERTS', 'UPDATE', :NEW.alert_id, v_username, 'N', 'Y');
END;
/

-- Trigger 4: Audit Flood Incident Insert
CREATE OR REPLACE TRIGGER trg_audit_flood_inc
AFTER INSERT ON flood_incidents
FOR EACH ROW
DECLARE
    v_username VARCHAR2(50);
BEGIN
    SELECT username INTO v_username FROM users WHERE user_id = :NEW.recorded_by;
    
    INSERT INTO audit_log (table_name, action_type, record_id, changed_by, new_value)
    VALUES ('FLOOD_INCIDENTS', 'INSERT', :NEW.incident_id, v_username, 'Severity ' || :NEW.severity);
END;
/