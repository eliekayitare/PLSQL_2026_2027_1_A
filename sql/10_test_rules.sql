-- Tries to break each business rule with the three demo users and prints PASS or FAIL for each test, then undoes every change it made.

SET SERVEROUTPUT ON

DECLARE
  v_admin    users.user_id%TYPE;
  v_analyst  users.user_id%TYPE;
  v_leader   users.user_id%TYPE;
  v_new_user users.user_id%TYPE;
  v_inactive users.user_id%TYPE;
  v_crop     items.item_id%TYPE;
  v_rec_2025 production_records.record_id%TYPE;
  v_rec_2026 production_records.record_id%TYPE;
  v_dummy    NUMBER;
  v_alert    alerts.alert_id%TYPE;
  v_value    NUMBER;
  v_text     VARCHAR2(100);
  v_last_history change_history.history_id%TYPE;
  v_passed   PLS_INTEGER := 0;
  v_failed   PLS_INTEGER := 0;

  PROCEDURE result (p_test IN VARCHAR2, p_expected IN NUMBER, p_got IN NUMBER) IS
  BEGIN
    IF p_expected = p_got THEN
      v_passed := v_passed + 1;
      DBMS_OUTPUT.PUT_LINE('PASS  ' || p_test);
    ELSE
      v_failed := v_failed + 1;
      DBMS_OUTPUT.PUT_LINE('FAIL  ' || p_test || ' (expected ' || p_expected || ', got ' || p_got || ')');
    END IF;
  END result;

BEGIN
  SELECT user_id INTO v_admin   FROM users WHERE username = 'admin';
  SELECT user_id INTO v_analyst FROM users WHERE username = 'analyst';
  SELECT user_id INTO v_leader  FROM users WHERE username = 'leader';
  SELECT user_id INTO v_inactive FROM users WHERE username = 'former_analyst';
  SELECT MIN(item_id) INTO v_crop FROM items WHERE item_type = 'CROP';
  SELECT NVL(MAX(history_id), 0) INTO v_last_history FROM change_history;

  BEGIN
    pkg_records.add_record(v_analyst, v_crop, 2025, -5, 10, NULL, v_dummy);
    result('Rule 1: negative area is refused', -20001, 0);
  EXCEPTION WHEN OTHERS THEN result('Rule 1: negative area is refused', -20001, SQLCODE);
  END;

  BEGIN
    pkg_records.add_record(v_analyst, v_crop, 2025, NULL, 10, NULL, v_dummy);
    result('Rule 1: crop production without area is refused', -20001, 0);
  EXCEPTION WHEN OTHERS THEN result('Rule 1: crop production without area is refused', -20001, SQLCODE);
  END;

  BEGIN
    pkg_records.add_record(v_analyst, v_crop, 2025, 0, 10, NULL, v_dummy);
    result('Rule 1: crop production with zero area is refused', -20001, 0);
  EXCEPTION WHEN OTHERS THEN result('Rule 1: crop production with zero area is refused', -20001, SQLCODE);
  END;

  pkg_records.add_record(v_analyst, v_crop, 2025, 100, 250, NULL, v_rec_2025);
  SELECT yield INTO v_value FROM production_records WHERE record_id = v_rec_2025;
  result('Rule 2: yield is calculated (250 t / 100 ha = 2.5)', 2.5, v_value);

  pkg_records.add_record(v_analyst, v_crop, 2026, 100, 100, NULL, v_rec_2026);
  SELECT COUNT(*) INTO v_value FROM alerts WHERE record_id = v_rec_2026 AND alert_type = 'YEARLY_DROP';
  result('Rule 3: a 60% yield drop creates an alert', 1, v_value);

  INSERT INTO forecasts (item_id, forecast_year, measure, predicted_value, model_name, created_by)
  VALUES (v_crop, 2030, 'YIELD', 5, 'LINEAR_REGRESSION', v_analyst);
  pkg_records.add_record(v_analyst, v_crop, 2030, 100, 200, NULL, v_dummy);
  SELECT COUNT(*) INTO v_value FROM alerts WHERE record_id = v_dummy AND alert_type = 'BELOW_FORECAST';
  result('Trigger: a yield 60% below its forecast creates an alert', 1, v_value);

  BEGIN
    pkg_records.add_record(v_leader, v_crop, 2027, 100, 100, NULL, v_dummy);
    result('Roles: cooperative leader cannot add records', -20010, 0);
  EXCEPTION WHEN OTHERS THEN result('Roles: cooperative leader cannot add records', -20010, SQLCODE);
  END;

  BEGIN
    pkg_users.create_user(v_analyst, 'test_user', 'Test User', 'RAB', 'ANALYST', v_dummy);
    result('Rule 4: analyst cannot create accounts', -20004, 0);
  EXCEPTION WHEN OTHERS THEN result('Rule 4: analyst cannot create accounts', -20004, SQLCODE);
  END;

  BEGIN
    pkg_users.create_user(v_leader, 'test_user', 'Test User', 'NAICO', 'ANALYST', v_dummy);
    result('Rule 4: cooperative leader cannot create accounts', -20004, 0);
  EXCEPTION WHEN OTHERS THEN result('Rule 4: cooperative leader cannot create accounts', -20004, SQLCODE);
  END;

  pkg_users.create_user(v_admin, 'test_user', 'Test User', 'RAB', 'ANALYST', v_new_user);
  pkg_users.set_status(v_admin, v_new_user, 'INACTIVE');
  SELECT status INTO v_text FROM users WHERE user_id = v_new_user;
  result('Rule 4: admin creates and deactivates an account', 1, CASE v_text WHEN 'INACTIVE' THEN 1 ELSE 0 END);

  BEGIN
    pkg_records.add_record(v_inactive, v_crop, 2027, 100, 100, NULL, v_dummy);
    result('Rule 4: inactive user cannot perform actions', -20009, 0);
  EXCEPTION WHEN OTHERS THEN result('Rule 4: inactive user cannot perform actions', -20009, SQLCODE);
  END;

  BEGIN
    pkg_alerts.set_thresholds(v_analyst, 25, 10);
    result('Rule 5: analyst cannot change the alert threshold', -20005, 0);
  EXCEPTION WHEN OTHERS THEN result('Rule 5: analyst cannot change the alert threshold', -20005, SQLCODE);
  END;

  BEGIN
    pkg_alerts.set_thresholds(v_admin, 150, 10);
    result('Rule 3: a threshold above 100% is refused', -20003, 0);
  EXCEPTION WHEN OTHERS THEN result('Rule 3: a threshold above 100% is refused', -20003, SQLCODE);
  END;

  pkg_alerts.set_thresholds(v_admin, 25, 10);
  result('Rule 5: admin changes the alert threshold to 25%', 25, pkg_alerts.drop_threshold);

  BEGIN
    pkg_records.approve_record(v_leader, v_rec_2025);
    result('Rule 6: cooperative leader cannot approve records', -20006, 0);
  EXCEPTION WHEN OTHERS THEN result('Rule 6: cooperative leader cannot approve records', -20006, SQLCODE);
  END;

  pkg_records.approve_record(v_analyst, v_rec_2025);
  SELECT status INTO v_text FROM production_records WHERE record_id = v_rec_2025;
  result('Rule 6: analyst approves a record', 1, CASE v_text WHEN 'APPROVED' THEN 1 ELSE 0 END);

  SELECT COUNT(*) INTO v_value
  FROM   change_history
  WHERE  table_name = 'PRODUCTION_RECORDS' AND record_id = v_rec_2025
  AND    action = 'APPROVE' AND changed_by = v_analyst;
  result('Rule 8: history names the app user who approved', 1, v_value);

  pkg_records.update_record(v_analyst, v_rec_2025, 100, 260, NULL);
  SELECT status INTO v_text FROM production_records WHERE record_id = v_rec_2025;
  result('Trigger: editing an approved record sends it back to review', 1,
         CASE WHEN v_text <> 'APPROVED' THEN 1 ELSE 0 END);

  BEGIN
    INSERT INTO production_records (item_id, year, area_harvested, production, created_by)
    VALUES (v_crop, 2028, 10, 20, v_leader);
    result('Trigger: direct insert by a cooperative leader is blocked', -20010, 0);
  EXCEPTION WHEN OTHERS THEN result('Trigger: direct insert by a cooperative leader is blocked', -20010, SQLCODE);
  END;

  BEGIN
    UPDATE production_records SET production = -1, updated_by = v_analyst WHERE record_id = v_rec_2025;
    result('Trigger: direct update to a negative value is blocked', -20001, 0);
  EXCEPTION WHEN OTHERS THEN result('Trigger: direct update to a negative value is blocked', -20001, SQLCODE);
  END;

  SELECT MIN(alert_id) INTO v_alert FROM alerts WHERE record_id = v_rec_2026;

  BEGIN
    pkg_alerts.close_alert(v_analyst, v_alert, 'ok');
    result('Rule 7: closing an alert with a too-short note is refused', -20007, 0);
  EXCEPTION WHEN OTHERS THEN result('Rule 7: closing an alert with a too-short note is refused', -20007, SQLCODE);
  END;

  BEGIN
    pkg_alerts.close_alert(v_leader, v_alert, 'Checked with the cooperative, poor rains');
    result('Roles: cooperative leader cannot close alerts', -20010, 0);
  EXCEPTION WHEN OTHERS THEN result('Roles: cooperative leader cannot close alerts', -20010, SQLCODE);
  END;

  pkg_alerts.close_alert(v_analyst, v_alert, 'Checked with the cooperative, poor rains');
  SELECT status INTO v_text FROM alerts WHERE alert_id = v_alert;
  result('Rule 7: analyst closes an alert with a note', 1, CASE v_text WHEN 'CLOSED' THEN 1 ELSE 0 END);

  SELECT COUNT(DISTINCT action) INTO v_value
  FROM   change_history
  WHERE  action IN ('INSERT', 'APPROVE', 'DEACTIVATE', 'SET_THRESHOLD', 'CLOSE')
  AND    history_id > v_last_history;
  result('Rule 8: inserts, approvals, deactivation, threshold and closing are in history', 5, v_value);

  ROLLBACK;

  DBMS_OUTPUT.PUT_LINE('-----');
  DBMS_OUTPUT.PUT_LINE('Passed: ' || v_passed || '   Failed: ' || v_failed);
  DBMS_OUTPUT.PUT_LINE('All test changes were rolled back.');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Test run stopped: ' || SQLERRM);
END;
/
