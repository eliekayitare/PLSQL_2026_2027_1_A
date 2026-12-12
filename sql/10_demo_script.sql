-- 10: live demo script. Follows the 14-step order of the instructor's demo video.
-- Run block by block in VS Code (Oracle SQL Developer extension) or:  python python/run_sql.py sql/10_demo_script.sql

PROMPT === STEP 4: tables and constraints exist ===
SELECT table_name,
       COUNT(CASE WHEN constraint_type = 'P' THEN 1 END) pk,
       COUNT(CASE WHEN constraint_type = 'R' THEN 1 END) fk,
       COUNT(CASE WHEN constraint_type = 'C' THEN 1 END) chk
  FROM user_constraints GROUP BY table_name ORDER BY table_name;

PROMPT === STEP 5: load report (run python/load_staging.py --run first) ===
SELECT * FROM v_load_report;
SELECT reason, raw_date, raw_blood_type, raw_donations FROM load_rejects
 WHERE load_run_id = (SELECT MAX(load_run_id) FROM load_runs) FETCH FIRST 5 ROWS ONLY;
SELECT quality_flag, COUNT(*) days FROM daily_donations GROUP BY quality_flag;

PROMPT === STEP 6: break each business rule once, then run it correctly ===
DECLARE
  l_off  NUMBER := pkg_security.user_id_of('officer_grace');
  l_stf  NUMBER := pkg_security.user_id_of('staff_chuk');
  l_bank NUMBER; l_donor NUMBER; l_don NUMBER; l_req NUMBER; l_new NUMBER;
BEGIN
  SELECT hospital_id INTO l_bank FROM hospitals WHERE hospital_type = 'BLOOD_BANK' FETCH FIRST 1 ROWS ONLY;
  SELECT donor_id INTO l_donor FROM v_eligible_donors WHERE blood_type = 'O+' FETCH FIRST 1 ROWS ONLY;
  -- R7: volume 900 ml
  BEGIN pkg_donor.record_donation(l_off, l_donor, l_bank, 900, SYSDATE, l_don);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('R7 -> ' || SQLERRM); END;
  -- R1: donor who gave blood 30 days ago
  UPDATE donors SET last_donation_date = TRUNC(SYSDATE) - 30 WHERE donor_id = l_donor;
  BEGIN pkg_donor.record_donation(l_off, l_donor, l_bank, 450, SYSDATE, l_don);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('R1 -> ' || SQLERRM); END;
  UPDATE donors SET last_donation_date = TRUNC(SYSDATE) - 120 WHERE donor_id = l_donor;
  pkg_donor.record_donation(l_off, l_donor, l_bank, 450, SYSDATE, l_don);   -- now allowed
  -- R6: age 15
  BEGIN
    pkg_donor.register_donor(l_off, 'DEMO-X01', 'Too Young', 'M', ADD_MONTHS(SYSDATE, -12*15), 'A+', 'Gasabo', '0780000000', l_new);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('R6 -> ' || SQLERRM); END;
  -- R2: a blood type with zero stock
  UPDATE blood_stock SET units_available = 0
   WHERE blood_type_id = (SELECT blood_type_id FROM blood_types WHERE code = 'AB-');
  BEGIN pkg_hospital.create_request(l_stf, 'AB-', 2, 'ROUTINE', l_req);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('R2 -> ' || SQLERRM); END;
  -- R8: request more units than we have
  pkg_hospital.create_request(l_stf, 'O+', 500, 'ROUTINE', l_req);
  BEGIN pkg_officer.approve_request(l_off, l_req);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('R8 -> ' || SQLERRM); END;
  ROLLBACK;   -- the demo leaves no trace
END;
/

PROMPT === STEP 7: inactive account and wrong role ===
DECLARE
  l_admin NUMBER := pkg_security.user_id_of('admin_eric');
  l_off   NUMBER := pkg_security.user_id_of('officer_paul');
  l_don   NUMBER := pkg_security.user_id_of('donor_aline');
BEGIN
  pkg_admin.set_user_status(l_admin, l_off, 'INACTIVE');
  BEGIN pkg_officer.approve_request(l_off, 1);        -- R4
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('R4 -> ' || SQLERRM); END;
  BEGIN pkg_officer.approve_request(l_don, 1);        -- R5
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('R5 -> ' || SQLERRM); END;
  BEGIN pkg_admin.delete_donor(l_off, 1);             -- R3 through the package
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('R3 -> ' || SQLERRM); END;
  pkg_admin.set_user_status(l_admin, l_off, 'ACTIVE');
  COMMIT;
END;
/
-- R3 again, straight from SQL Developer (no package): the trigger still blocks it
BEGIN
  DELETE FROM donors WHERE donor_id = 1;
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('R3 direct DELETE -> ' || SQLERRM);
END;
/

PROMPT === STEP 8: triggers fire (automatic actions) ===
DECLARE
  l_off NUMBER := pkg_security.user_id_of('officer_grace');
  l_stf NUMBER := pkg_security.user_id_of('staff_chuk');
  l_req NUMBER;
BEGIN
  pkg_hospital.create_request(l_stf, 'A+', 9, 'URGENT', l_req);   -- fires trg_request_urgent_alert
  pkg_officer.approve_request(l_off, l_req);                       -- fires trg_unit_stock_sync, trg_stock_low_alert, trg_request_times
  COMMIT;
END;
/
SELECT trigger_name, triggering_event, table_name FROM user_triggers ORDER BY table_name, trigger_name;
SELECT alert_type, blood_type, message FROM v_alerts_feed ORDER BY alert_id DESC FETCH FIRST 5 ROWS ONLY;
SELECT blood_type, units_available, stock_status FROM v_stock_by_type ORDER BY blood_type;

PROMPT === STEP 9: history (who, what, when) ===
SELECT changed_at, changed_by, action, table_name, record_id, new_value
  FROM audit_log ORDER BY audit_id DESC FETCH FIRST 8 ROWS ONLY;

PROMPT === STEP 10: questions on the real data ===
SELECT * FROM v_group_share ORDER BY share_pct DESC;
SELECT * FROM v_weekday_donations ORDER BY weekday_no;
SELECT year, total_donations, avg_daily_donations FROM v_yearly_donations WHERE abo_group = 'ALL' ORDER BY year;

PROMPT === STEP 11: prediction (run python/predict.py first) ===
SELECT * FROM v_forecast_eval ORDER BY abo_group, method;
SELECT * FROM v_forecast_latest ORDER BY abo_group, forecast_month;

PROMPT === STEP 14: change a rule live ===
-- Instructor: "make the gap 60 days". Edit c_min_gap_days in pkg_rules, recompile, and re-run the R1 test above.
-- Dependent packages and triggers recompile automatically; or run: ALTER PACKAGE pkg_rules COMPILE;
