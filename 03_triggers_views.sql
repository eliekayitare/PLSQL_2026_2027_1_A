-- ==========================================================
-- 03_triggers_views.sql
-- Automated Database Triggers & Read-Only AI Views
-- ==========================================================

-- 1. Urgent Alert Trigger
CREATE OR REPLACE TRIGGER trg_urgent_fault_alert
AFTER INSERT ON fault_reports
FOR EACH ROW
BEGIN
    IF :NEW.priority_score >= pkg_rules.c_urgent_threshold THEN
        INSERT INTO fault_alerts (report_id, facility_id, message)
        VALUES (:NEW.report_id, :NEW.facility_id, 'URGENT: Priority score ' || :NEW.priority_score || ' exceeds threshold ' || pkg_rules.c_urgent_threshold);
    END IF;
END;
/

-- 2. Facility Status Degradation Trigger
CREATE OR REPLACE TRIGGER trg_facility_fault_status
AFTER INSERT ON fault_reports
FOR EACH ROW
BEGIN
    UPDATE water_facilities
    SET status = CASE WHEN :NEW.severity >= 4 THEN 'NON_FUNCTIONAL' ELSE 'PARTIAL' END
    WHERE facility_id = :NEW.facility_id;
END;
/

-- 3. Technician Busy Lock Trigger
CREATE OR REPLACE TRIGGER trg_tech_set_busy
AFTER INSERT ON maintenance_tasks
FOR EACH ROW
BEGIN
    UPDATE technicians SET availability = 'BUSY' WHERE tech_id = :NEW.tech_id;
END;
/

-- 4. Auto-Close Workflow & Facility Restoration Trigger
CREATE OR REPLACE TRIGGER trg_repair_auto_close
AFTER INSERT ON repair_records
FOR EACH ROW
DECLARE
    v_rep_id  NUMBER;
    v_tech_id NUMBER;
    v_fac_id  NUMBER;
BEGIN
    UPDATE maintenance_tasks SET task_status = 'COMPLETED' WHERE task_id = :NEW.task_id
    RETURNING report_id, tech_id INTO v_rep_id, v_tech_id;

    UPDATE technicians SET availability = 'AVAILABLE' WHERE tech_id = v_tech_id;

    UPDATE fault_reports SET status = 'RESOLVED' WHERE report_id = v_rep_id
    RETURNING facility_id INTO v_fac_id;

    UPDATE water_facilities SET status = 'FUNCTIONAL', last_maintained = SYSDATE WHERE facility_id = v_fac_id;
END;
/

-- 5. Read-Only AI Views
CREATE OR REPLACE VIEW v_ai_fault_summary AS
SELECT 
    l.district,
    ft.type_name AS facility_type,
    COUNT(fr.report_id) AS total_faults,
    ROUND(AVG(fr.priority_score), 1) AS avg_priority
FROM fault_reports fr
JOIN water_facilities wf ON fr.facility_id = wf.facility_id
JOIN locations l ON wf.location_id = l.location_id
JOIN facility_types ft ON wf.type_id = ft.type_id
GROUP BY l.district, ft.type_name;

CREATE OR REPLACE VIEW v_ai_predictions AS
SELECT 
    wf.wpdx_code,
    l.district,
    ft.type_name,
    mp.risk_score,
    mp.predicted_window
FROM maintenance_predictions mp
JOIN water_facilities wf ON mp.facility_id = wf.facility_id
JOIN locations l ON wf.location_id = l.location_id
JOIN facility_types ft ON wf.type_id = ft.type_id;

GRANT SELECT ON v_ai_fault_summary TO ai_reader;
GRANT SELECT ON v_ai_predictions TO ai_reader;
