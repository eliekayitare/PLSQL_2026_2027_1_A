SET PAGESIZE 50
SET LINESIZE 120
SET SERVEROUTPUT ON;

-- ==========================================================
-- STEP 4: PROVE TABLES & NAMED CONSTRAINTS EXIST
-- ==========================================================
COLUMN table_name FORMAT A24
COLUMN pk FORMAT 99
COLUMN fk FORMAT 99
COLUMN chk FORMAT 99

SELECT table_name,
       COUNT(CASE WHEN constraint_type = 'P' THEN 1 END) AS pk,
       COUNT(CASE WHEN constraint_type = 'R' THEN 1 END) AS fk,
       COUNT(CASE WHEN constraint_type = 'C' THEN 1 END) AS chk
FROM user_constraints
WHERE table_name IN (
    'APP_USERS', 'AUDIT_LOG', 'FACILITY_TYPES', 'FAULT_ALERTS',
    'FAULT_REPORTS', 'FAULT_TYPES', 'LOAD_REJECTS', 'LOCATIONS',
    'MAINTENANCE_PREDICTIONS', 'MAINTENANCE_TASKS', 'PREDICTION_EVAL',
    'REPAIR_RECORDS', 'STAGING_WATER_POINTS', 'TECHNICIANS',
    'USER_ROLES', 'WATER_FACILITIES'
)
GROUP BY table_name
ORDER BY table_name;

-- ==========================================================
-- STEP 5: SHOW REAL DATA LOAD REPORT & QUARANTINED ROWS
-- ==========================================================
COLUMN reason FORMAT A25
COLUMN raw_wpdx_id FORMAT A16
COLUMN raw_district FORMAT A15
COLUMN raw_type FORMAT A20

SELECT COUNT(*) AS clean_facilities FROM water_facilities;
SELECT reason, COUNT(*) AS rejected_count FROM load_rejects GROUP BY reason;
SELECT load_run_id, reason, raw_wpdx_id, raw_district, raw_type FROM load_rejects WHERE ROWNUM <= 5;

-- ==========================================================
-- STEP 6: BREAK BUSINESS RULES ON PURPOSE (Then Succeed)
-- ==========================================================
BEGIN
    pkg_water_ops.submit_fault(p_user_id => 2, p_facility_id => 1, p_fault_type_id => 1, p_severity => 9, p_desc => 'Invalid severity');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED AS EXPECTED: ' || SQLERRM);
END;
/

EXEC pkg_water_ops.submit_fault(p_user_id => 2, p_facility_id => 1, p_fault_type_id => 1, p_severity => 5, p_desc => 'Critical pump failure');

-- ==========================================================
-- STEP 7: PROVE INACTIVE USERS & WRONG ROLES ARE BLOCKED
-- ==========================================================
BEGIN
    pkg_water_ops.assign_technician(p_user_id => 4, p_report_id => 1, p_tech_id => 1);
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED AS EXPECTED: ' || SQLERRM);
END;
/

BEGIN
    pkg_water_ops.assign_technician(p_user_id => 2, p_report_id => 1, p_tech_id => 1);
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED AS EXPECTED: ' || SQLERRM);
END;
/

EXEC pkg_water_ops.assign_technician(p_user_id => 3, p_report_id => 1, p_tech_id => 1);

-- ==========================================================
-- STEP 8: SHOW TRIGGERS & AUTOMATIC ALERTS
-- ==========================================================
COLUMN trigger_name FORMAT A26
COLUMN triggering_event FORMAT A16
COLUMN table_name FORMAT A20
COLUMN status FORMAT A10
COLUMN message FORMAT A55

SELECT trigger_name, triggering_event, table_name, status FROM user_triggers WHERE trigger_name LIKE 'TRG_%' ORDER BY trigger_name;
SELECT alert_id, report_id, facility_id, message FROM fault_alerts ORDER BY alert_id DESC FETCH FIRST 5 ROWS ONLY;

-- ==========================================================
-- STEP 9: SHOW APPLICATION-LEVEL AUDIT HISTORY
-- ==========================================================
COLUMN changed_at FORMAT A28
COLUMN changed_by FORMAT A16
COLUMN action FORMAT A10
COLUMN new_value FORMAT A25

SELECT changed_at, changed_by, action, table_name, record_id, new_value FROM audit_log ORDER BY audit_id DESC FETCH FIRST 8 ROWS ONLY;

-- ==========================================================
-- STEP 11: SHOW PREDICTION COMPARISON & TOP RISKS
-- ==========================================================
COLUMN method FORMAT A26
COLUMN wpdx_code FORMAT A15
COLUMN district FORMAT A14
COLUMN type_name FORMAT A22
COLUMN predicted_window FORMAT A16

SELECT method, test_months, mae_faults FROM prediction_eval;
SELECT wpdx_code, district, type_name, risk_score, predicted_window FROM v_ai_predictions ORDER BY risk_score DESC FETCH FIRST 5 ROWS ONLY;

-- ==========================================================
-- STEP 13 (Option B): COMPLETE REPAIR & AUTO-CLOSE WORKFLOW
-- ==========================================================
DECLARE
    v_latest_task NUMBER;
BEGIN
    SELECT MAX(task_id) INTO v_latest_task FROM maintenance_tasks WHERE task_status = 'ACTIVE';
    pkg_water_ops.complete_repair(p_user_id => 5, p_task_id => v_latest_task, p_cost => 25000, p_notes => 'Replaced worn cylinder seals');
    DBMS_OUTPUT.PUT_LINE('Repair completed for Task ID: ' || v_latest_task);
END;
/

SELECT facility_id, wpdx_code, status, last_maintained FROM water_facilities WHERE facility_id = 1;

-- ==========================================================
-- STEP 14: LIVE RULE CHANGE (Lower Urgent Threshold 80 -> 60)
-- ==========================================================
CREATE OR REPLACE PACKAGE pkg_rules AS
    c_min_severity       CONSTANT NUMBER := 1;
    c_max_severity       CONSTANT NUMBER := 5;
    c_urgent_threshold   CONSTANT NUMBER := 60;
    c_max_repair_cost    CONSTANT NUMBER := 500000;
END pkg_rules;
/

EXEC pkg_water_ops.submit_fault(p_user_id => 2, p_facility_id => 2, p_fault_type_id => 2, p_severity => 3, p_desc => 'Moderate pipe leak now flagged urgent');
SELECT alert_id, report_id, facility_id, message FROM fault_alerts ORDER BY alert_id DESC FETCH FIRST 2 ROWS ONLY;
