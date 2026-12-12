-- =====================================================================
-- Urban Waste & Recycling Monitoring System
-- 06_demo_rules.sql : demo of the whole flow + every business rule
-- Run AFTER 05_security_rules.sql, with F5 (Run Script).
-- Output appears in the Script Output panel. Take screenshots for the
-- report. Safe to run again (it resets the demo bins first).
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

-- reset the live demo data (not the real dataset)
DELETE FROM waste_outcomes;
DELETE FROM collection_tasks;
DELETE FROM alerts;
DELETE FROM sensor_readings;
UPDATE bins SET fill_level_pct = 0, status = 'GREEN';
UPDATE trucks SET status = 'AVAILABLE';
UPDATE system_settings SET setting_value = 80 WHERE setting_name = 'FULL_THRESHOLD_PCT';
UPDATE system_settings SET setting_value = 50 WHERE setting_name = 'NEARLY_FULL_THRESHOLD_PCT';
COMMIT;

PROMPT
PROMPT ===== PART 1: sensors send readings (operator_aline) =====
BEGIN
  pkg_waste_ops.record_reading('operator_aline', 'BIN-001', 30);
  pkg_waste_ops.record_reading('operator_aline', 'BIN-002', 65);
  pkg_waste_ops.record_reading('operator_aline', 'BIN-004', 95, 310);
  pkg_waste_ops.record_reading('operator_aline', 'BIN-003', 88, 95);
  pkg_waste_ops.record_reading('operator_aline', 'BIN-005', 82, 60, 70);
  pkg_waste_ops.record_reading('operator_aline', 'BIN-006', 85);
END;
/

PROMPT
PROMPT ===== PART 2: control center sees the situation =====
BEGIN
  pkg_waste_ops.show_dashboard('operator_aline');
  pkg_waste_ops.show_full_bins('operator_aline');
END;
/
SELECT a.alert_id, b.bin_code, a.alert_type, a.message, a.status
FROM alerts a JOIN bins b ON b.bin_id = a.bin_id ORDER BY a.alert_id;

PROMPT
PROMPT ===== PART 3: trucks are assigned, drivers are notified =====
BEGIN
  pkg_waste_ops.assign_truck('operator_aline', 'BIN-004');   -- system picks the truck
END;
/

PROMPT
PROMPT ===== PART 4: business rules that STOP wrong actions =====
PROMPT --- R1: fill level above 100
BEGIN
  pkg_waste_ops.record_reading('operator_aline', 'BIN-001', 150);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/
PROMPT --- R6: assigning a bin that is not full (BIN-001 is GREEN)
BEGIN
  pkg_waste_ops.assign_truck('operator_aline', 'BIN-001');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/
PROMPT --- R3: second task for a bin that already has an open task
BEGIN
  pkg_waste_ops.assign_truck('operator_aline', 'BIN-004');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/
PROMPT --- R4: hazardous bin given to a truck that is not approved (TRK-03)
BEGIN
  pkg_waste_ops.assign_truck('operator_aline', 'BIN-003', 'TRK-03');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/
PROMPT --- the right way: the system picks the approved truck for hazardous waste
BEGIN
  pkg_waste_ops.assign_truck('operator_aline', 'BIN-003');
END;
/
PROMPT --- R5: assigning a truck that is already busy (TRK-01)
BEGIN
  pkg_waste_ops.assign_truck('operator_aline', 'BIN-006', 'TRK-01');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/

PROMPT
PROMPT ===== PART 5: roles and accounts =====
PROMPT --- a driver tries to assign trucks (not allowed for DRIVER)
BEGIN
  pkg_waste_ops.assign_truck('driver_jean', 'BIN-006');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/
PROMPT --- an inactive driver tries to see tasks
BEGIN
  pkg_waste_ops.show_my_tasks('driver_old');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/
PROMPT --- an unknown user tries to see the dashboard
BEGIN
  pkg_waste_ops.show_dashboard('hacker');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/
PROMPT --- an operator tries to create a user (admin only)
BEGIN
  pkg_waste_ops.add_user('operator_aline', 'new_user', 'New User', 'DRIVER');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/
PROMPT --- admin changes thresholds: FULL below NEARLY_FULL is refused
BEGIN
  pkg_waste_ops.set_threshold('admin_divin', 'FULL_THRESHOLD_PCT', 40);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/

PROMPT
PROMPT ===== PART 6: drivers work =====
BEGIN
  pkg_waste_ops.show_my_tasks('driver_jean');
  pkg_waste_ops.show_my_tasks('driver_marie');
END;
/
PROMPT --- R8: driver_marie tries to close the task of driver_jean's truck
DECLARE
  v_task NUMBER;
BEGIN
  SELECT t.task_id INTO v_task FROM collection_tasks t JOIN bins b ON b.bin_id = t.bin_id
  WHERE b.bin_code = 'BIN-004' AND t.status = 'ASSIGNED';
  pkg_waste_ops.complete_collection('driver_marie', v_task, 300);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/
PROMPT --- driver_jean completes his task: bin reset, truck free, history written
DECLARE
  v_task NUMBER;
BEGIN
  SELECT t.task_id INTO v_task FROM collection_tasks t JOIN bins b ON b.bin_id = t.bin_id
  WHERE b.bin_code = 'BIN-004' AND t.status = 'ASSIGNED';
  pkg_waste_ops.complete_collection('driver_jean', v_task, 310.5);
END;
/
PROMPT --- R7: closing the same task twice
DECLARE
  v_task NUMBER;
BEGIN
  SELECT t.task_id INTO v_task FROM collection_tasks t JOIN bins b ON b.bin_id = t.bin_id
  WHERE b.bin_code = 'BIN-004' AND t.status = 'COLLECTED';
  pkg_waste_ops.complete_collection('driver_jean', v_task, 310.5);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED -> ' || SQLERRM);
END;
/

PROMPT
PROMPT ===== PART 7: dashboard after the work, and the history (who did what) =====
BEGIN
  pkg_waste_ops.show_dashboard('admin_divin');
  pkg_waste_ops.show_audit('admin_divin', 12);
END;
/
