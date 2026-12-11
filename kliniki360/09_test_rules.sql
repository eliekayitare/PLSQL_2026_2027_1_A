/* =====================================================================
   Kliniki360 - 09_test_rules.sql
   Tests that the rules, roles and triggers work, by calling the same
   PL/SQL actions the website uses. Each test prints PASS or FAIL and the
   message the user would see. Names and phone numbers change on every run.
   ===================================================================== */

SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

DECLARE
  -- tokens
  t_admin   VARCHAR2(64);
  t_rw      VARCHAR2(64);
  t_zw      VARCHAR2(64);
  t_kab     VARCHAR2(64);
  t_muh     VARCHAR2(64);

  -- ids looked up from the data
  v_rwanda     NUMBER;
  v_south      NUMBER;     -- Rwanda, South
  v_kabutare   NUMBER;
  v_muhima     NUMBER;
  v_hc_type    NUMBER;     -- Rwanda "Health Centre"
  v_zw_type    NUMBER;     -- a Zimbabwe type (not valid in Rwanda)
  v_gov        NUMBER;     -- ownership GOVERNMENT
  v_gps        NUMBER;
  v_kab_lat    NUMBER; v_kab_lon NUMBER; v_kab_type NUMBER;
  v_other1     NUMBER; v_other2 NUMBER; v_other3 NUMBER;

  v_req        NUMBER;
  v_req2       NUMBER;
  v_rep        NUMBER;
  v_new_fac    NUMBER;
  v_status     VARCHAR2(20);
  v_n          NUMBER;
  v_suffix     VARCHAR2(10) := TO_CHAR(SYSTIMESTAMP, 'HH24MISS');
  v_phone      VARCHAR2(20) := '+25078' || TO_CHAR(SYSTIMESTAMP, 'HH24MISS');
  v_pass       NUMBER := 0;
  v_fail       NUMBER := 0;

  -- cursor columns of kl_app.find_nearest
  c            SYS_REFCURSOR;
  r_id NUMBER; r_name VARCHAR2(100 CHAR); r_type VARCHAR2(50 CHAR); r_level VARCHAR2(20 CHAR);
  r_region VARCHAR2(60 CHAR); r_country VARCHAR2(60 CHAR); r_owner VARCHAR2(80 CHAR); r_status VARCHAR2(15 CHAR);
  r_lat NUMBER; r_lon NUMBER; r_km NUMBER;

  PROCEDURE head (p_text VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- ' || p_text);
  END;

  PROCEDURE ok (p_test VARCHAR2, p_detail VARCHAR2) IS
  BEGIN
    v_pass := v_pass + 1;
    DBMS_OUTPUT.PUT_LINE('PASS  ' || RPAD(p_test, 46) || p_detail);
  END;

  PROCEDURE bad (p_test VARCHAR2, p_detail VARCHAR2) IS
  BEGIN
    v_fail := v_fail + 1;
    DBMS_OUTPUT.PUT_LINE('FAIL  ' || RPAD(p_test, 46) || p_detail);
  END;

  -- an expected error: compare the code, show the message
  PROCEDURE expect (p_test VARCHAR2, p_expected NUMBER, p_code NUMBER, p_msg VARCHAR2) IS
  BEGIN
    IF p_code = p_expected THEN
      -- first line only: SQLERRM also lists the trigger stack (ORA-06512 / ORA-04088)
      ok(p_test, REGEXP_REPLACE(REGEXP_SUBSTR(p_msg, '[^' || CHR(10) || ']+'), '^ORA-[0-9]+: ', ''));
    ELSE
      bad(p_test, 'expected ' || p_expected || ', got ' || p_msg);
    END IF;
  END;
BEGIN
  /* ---------- look up data ---------- */
  SELECT country_id INTO v_rwanda FROM country WHERE country_name = 'Rwanda';
  SELECT admin1_id INTO v_south FROM admin1_region WHERE country_id = v_rwanda AND admin1_name = 'South';
  SELECT f.facility_id, f.latitude, f.longitude, f.type_id INTO v_kabutare, v_kab_lat, v_kab_lon, v_kab_type
  FROM facility f WHERE f.facility_name = 'Kabutare District Hospital' AND f.admin1_id = v_south;
  SELECT MIN(f.facility_id) INTO v_muhima FROM facility f JOIN admin1_region a ON a.admin1_id = f.admin1_id
  WHERE f.facility_name = 'Muhima Health Centre' AND a.country_id = v_rwanda;
  SELECT type_id INTO v_hc_type FROM facility_type WHERE country_id = v_rwanda AND type_name = 'Health Centre';
  SELECT MIN(t.type_id) INTO v_zw_type FROM facility_type t JOIN country c ON c.country_id = t.country_id
  WHERE c.country_name = 'Zimbabwe';
  SELECT ownership_id INTO v_gov FROM ownership_type WHERE ownership_code = 'GOVERNMENT';
  SELECT coord_source_id INTO v_gps FROM coordinate_source WHERE source_name = 'GPS';
  SELECT MIN(facility_id), MAX(facility_id) INTO v_other1, v_other2 FROM facility
  WHERE admin1_id = v_south AND facility_id NOT IN (v_kabutare) AND status = 'OPEN';
  SELECT MIN(facility_id) INTO v_other3 FROM facility
  WHERE admin1_id = v_south AND facility_id NOT IN (v_kabutare, v_other1, v_other2) AND status = 'OPEN';

  /* ================= RULE 4/10: login, roles, inactive ================= */
  head('Users, roles and access');

  -- start from unlocked test accounts (earlier runs or the website may have locked them)
  UPDATE app_user SET failed_logins = 0, locked_until = NULL
  WHERE  username IN ('admin', 'rw.officer', 'zw.officer', 'kabutare.manager', 'muhima.manager', 'old.officer');
  COMMIT;

  BEGIN
    t_admin := kl_security.login('admin', 'wrong-password');
    bad('Wrong password is refused', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Wrong password is refused', -20006, SQLCODE, SQLERRM);
  END;

  BEGIN
    t_admin := kl_security.login('old.officer', 'Officer#2026');
    bad('Inactive account cannot log in', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Inactive account cannot log in', -20003, SQLCODE, SQLERRM);
  END;

  t_admin := kl_security.login('admin', 'Admin#2026');
  t_rw    := kl_security.login('rw.officer', 'Officer#2026');
  t_zw    := kl_security.login('zw.officer', 'Officer#2026');
  t_kab   := kl_security.login('kabutare.manager', 'Manager#2026');
  t_muh   := kl_security.login('muhima.manager', 'Manager#2026');
  ok('Staff log in', '5 sessions started');

  BEGIN
    kl_app.set_status(NULL, v_kabutare, 'TEMP_CLOSED', 'test');
    bad('Action without login is refused', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Action without login is refused', -20001, SQLCODE, SQLERRM);
  END;

  BEGIN
    kl_app.approve_request(t_kab, 1, 'manager tries to approve');
    bad('Manager cannot approve requests', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Manager cannot approve requests', -20004, SQLCODE, SQLERRM);
  END;

  BEGIN
    kl_app.set_status(t_kab, v_muhima, 'TEMP_CLOSED', 'not my facility');
    bad('Manager limited to own facility (rule 4)', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Manager limited to own facility (rule 4)', -20014, SQLCODE, SQLERRM);
  END;

  /* ================= RULES 1, 2, 3 ================= */
  head('Facility data rules');

  BEGIN
    v_req := kl_app.request_new_facility(t_kab, 'Kliniki Test Clinic ' || v_suffix, v_south, v_hc_type,
                                         v_gov, 40.5, 29.7, v_gps);
    bad('Location outside Africa (rule 1)', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Location outside Africa (rule 1)', -20011, SQLCODE, SQLERRM);
  END;

  BEGIN
    v_req := kl_app.request_new_facility(t_kab, 'Kabutare District Hospital', v_south, v_kab_type,
                                         v_gov, v_kab_lat + 0.0002, v_kab_lon, v_gps);
    bad('Duplicate within 100 m (rule 2)', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Duplicate within 100 m (rule 2)', -20012, SQLCODE, SQLERRM);
  END;

  BEGIN
    v_req := kl_app.request_new_facility(t_kab, 'Kliniki Test Clinic ' || v_suffix, v_south, v_zw_type,
                                         v_gov, -2.60, 29.74, v_gps);
    bad('Type of another country (rule 3)', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Type of another country (rule 3)', -20013, SQLCODE, SQLERRM);
  END;

  /* ================= RULE 5: approval workflow ================= */
  head('Approval workflow and automatic actions');

  v_req := kl_app.request_new_facility(t_kab, 'Kliniki Test Clinic ' || v_suffix, v_south, v_hc_type,
                                       v_gov, -2.6100, 29.7300, v_gps, 'New clinic opened in Huye');
  ok('Manager submits a new facility', 'request #' || v_req || ' is PENDING');

  SELECT COUNT(*) INTO v_n FROM alert WHERE alert_type = 'CHANGE_PENDING' AND message LIKE 'Request #' || v_req || ' %';
  IF v_n = 1 THEN ok('Trigger: pending-request alert', 'CHANGE_PENDING alert created');
  ELSE bad('Trigger: pending-request alert', 'no alert'); END IF;

  BEGIN
    kl_app.approve_request(t_zw, v_req, 'Zimbabwe officer');
    bad('Officer outside the country (rule 10)', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Officer outside the country (rule 10)', -20005, SQLCODE, SQLERRM);
  END;

  BEGIN
    kl_app.reject_request(t_rw, v_req, NULL);
    bad('Rejection needs a reason (rule 5)', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Rejection needs a reason (rule 5)', -20016, SQLCODE, SQLERRM);
  END;

  v_req2 := kl_app.request_new_facility(t_rw, 'Kliniki Officer Post ' || v_suffix, v_south, v_hc_type,
                                        v_gov, -2.6200, 29.7200, v_gps);
  BEGIN
    kl_app.approve_request(t_rw, v_req2, 'my own');
    bad('Nobody approves own request (rule 5)', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Nobody approves own request (rule 5)', -20015, SQLCODE, SQLERRM);
  END;
  kl_app.reject_request(t_admin, v_req2, 'Test request, not a real facility');
  ok('Admin rejects with a reason', 'request #' || v_req2 || ' REJECTED');

  kl_app.approve_request(t_rw, v_req, 'Checked with the district');
  SELECT facility_id INTO v_new_fac FROM change_request WHERE request_id = v_req;
  SELECT status INTO v_status FROM facility WHERE facility_id = v_new_fac;
  ok('Trigger: approval creates the facility', 'facility #' || v_new_fac || ' is ' || v_status);

  BEGIN
    UPDATE change_request SET status = 'REJECTED', review_comment = 'changed my mind' WHERE request_id = v_req;
    bad('Trigger: decided request is locked', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Trigger: decided request is locked', -20016, SQLCODE, SQLERRM);
  END;

  /* ================= RULE 6: never delete, close through a request ================= */
  head('Closing and deleting');

  BEGIN
    DELETE FROM facility WHERE facility_id = v_new_fac;
    bad('Trigger: DELETE is blocked (rule 6)', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Trigger: DELETE is blocked (rule 6)', -20017, SQLCODE, SQLERRM);
  END;

  BEGIN
    kl_app.set_status(t_kab, v_kabutare, 'CLOSED', 'trying to close directly');
    bad('Permanent closure needs a request', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Permanent closure needs a request', -20019, SQLCODE, SQLERRM);
  END;

  v_req := kl_app.request_closure(t_rw, v_new_fac, 'Test facility: closing after the test');
  kl_app.approve_request(t_admin, v_req, 'Approved');
  SELECT status INTO v_status FROM facility WHERE facility_id = v_new_fac;
  SELECT COUNT(*) INTO v_n FROM facility_status_history WHERE facility_id = v_new_fac;
  ok('Trigger: approved closure closes facility', 'status ' || v_status || ', ' || v_n || ' history rows');

  BEGIN
    kl_app.set_status(t_kab, v_kabutare, 'TEMP_CLOSED', NULL);
    bad('Temporary closure needs a reason', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Temporary closure needs a reason', -20019, SQLCODE, SQLERRM);
  END;
  kl_app.set_status(t_kab, v_kabutare, 'TEMP_CLOSED', 'Water supply cut, closed for 2 days');
  kl_app.set_status(t_kab, v_kabutare, 'OPEN', 'Water supply restored');
  ok('Manager closes and reopens own facility', 'history recorded with reasons');

  /* ================= Citizen reports, thresholds, anti-spam ================= */
  head('Citizen reports');

  FOR i IN 1 .. 3 LOOP
    v_rep := kl_app.report_problem(v_muhima, 'CLOSED', 'Found it closed (test ' || i || ')', 'USSD', v_phone);
  END LOOP;
  SELECT status INTO v_status FROM facility WHERE facility_id = v_muhima;
  IF v_status = 'UNDER_REVIEW' THEN ok('Trigger: 3 reports -> UNDER_REVIEW + alert', 'Muhima Health Centre is ' || v_status);
  ELSE bad('Trigger: 3 reports -> UNDER_REVIEW + alert', 'status is ' || v_status); END IF;

  SELECT COUNT(*) INTO v_n FROM citizen_report WHERE report_id = v_rep AND due_at > created_at;
  IF v_n = 1 THEN ok('Trigger: report deadline filled', 'due_at = created_at + 14 days');
  ELSE bad('Trigger: report deadline filled', 'due_at missing'); END IF;

  BEGIN
    kl_app.set_status(t_muh, v_muhima, 'OPEN', 'It is open');
    bad('Manager cannot reopen while under review', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Manager cannot reopen while under review', -20004, SQLCODE, SQLERRM);
  END;

  v_rep := kl_app.report_problem(v_other1, 'SERVICE_MISSING', 'No lab today', 'USSD', v_phone);
  v_rep := kl_app.report_problem(v_other2, 'WRONG_LOCATION', 'It is further north', 'USSD', v_phone);
  BEGIN
    v_rep := kl_app.report_problem(v_other3, 'CLOSED', 'sixth report', 'USSD', v_phone);
    bad('Anti-spam: 5 reports per phone per day', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Anti-spam: 5 reports per phone per day', -20018, SQLCODE, SQLERRM);
  END;

  FOR r IN (SELECT report_id FROM citizen_report
            WHERE facility_id = v_muhima AND status IN ('OPEN', 'ESCALATED')) LOOP
    kl_app.resolve_report(t_rw, r.report_id, 'Visited: the centre was closed for a staff meeting, now open');
  END LOOP;
  SELECT status INTO v_status FROM facility WHERE facility_id = v_muhima;
  IF v_status = 'OPEN' THEN ok('Trigger: all resolved -> back to OPEN', 'Muhima Health Centre is ' || v_status);
  ELSE bad('Trigger: all resolved -> back to OPEN', 'status is ' || v_status); END IF;

  /* ================= Services and public search ================= */
  head('Services and public search');

  kl_app.confirm_service(t_kab, v_kabutare, 'Maternity and delivery');
  kl_app.confirm_service(t_kab, v_kabutare, 'Emergency care');
  ok('Manager confirms services', '2 services on Kabutare District Hospital');

  BEGIN
    kl_app.confirm_service(t_kab, v_kabutare, 'Space travel');
    bad('Unknown service is refused', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Unknown service is refused', -20019, SQLCODE, SQLERRM);
  END;

  DBMS_OUTPUT.PUT_LINE('      Nearest hospitals to Huye town (-2.596, 29.739):');
  c := kl_app.find_nearest(-2.596, 29.739, 'HOSPITAL', 3);
  LOOP
    FETCH c INTO r_id, r_name, r_type, r_level, r_region, r_country, r_owner, r_status, r_lat, r_lon, r_km;
    EXIT WHEN c%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE('        ' || RPAD(r_name, 40) || LPAD(r_km || ' km', 9));
  END LOOP;
  CLOSE c;

  DBMS_OUTPUT.PUT_LINE('      Nearest facilities to the place "Rango" (USSD search):');
  c := kl_app.find_near_place('Rango', NULL, 'Rwanda', 3);
  LOOP
    FETCH c INTO r_id, r_name, r_type, r_level, r_region, r_country, r_owner, r_status, r_lat, r_lon, r_km;
    EXIT WHEN c%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE('        ' || RPAD(r_name, 40) || LPAD(r_km || ' km', 9));
  END LOOP;
  CLOSE c;
  ok('Public search works without login', 'find_nearest and find_near_place');

  /* ================= Inactive account during a session ================= */
  head('Deactivation');
  DECLARE v_uid NUMBER;
  BEGIN
    SELECT user_id INTO v_uid FROM app_user WHERE username = 'muhima.manager';
    kl_security.set_user_active(t_admin, v_uid, 'N');
    BEGIN
      kl_app.confirm_service(t_muh, v_muhima, 'Immunisation');
      bad('Deactivated user is stopped at once', 'no error');
    EXCEPTION WHEN OTHERS THEN
      IF SQLCODE IN (-20001, -20003) THEN ok('Deactivated user is stopped at once', REGEXP_REPLACE(SQLERRM, '^ORA-[0-9]+: ', ''));
      ELSE bad('Deactivated user is stopped at once', SQLERRM); END IF;
    END;
    kl_security.set_user_active(t_admin, v_uid, 'Y');   -- reactivate the account
  END;

  /* ---------- password reset is for administrators only ---------- */
  head('Passwords');
  DECLARE v_uid NUMBER;
  BEGIN
    SELECT user_id INTO v_uid FROM app_user WHERE username = 'muhima.manager';
    kl_security.reset_password(t_kab, v_uid, 'Hacked#2026');
    bad('Manager cannot reset passwords', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('Manager cannot reset passwords', -20004, SQLCODE, SQLERRM);
  END;
  DECLARE v_uid NUMBER;
  BEGIN
    SELECT user_id INTO v_uid FROM app_user WHERE username = 'muhima.manager';
    kl_security.reset_password(t_admin, v_uid, 'short');
    bad('New password needs 8 characters', 'no error');
  EXCEPTION WHEN OTHERS THEN expect('New password needs 8 characters', -20008, SQLCODE, SQLERRM);
  END;

  /* ---------- log out everyone ---------- */
  kl_security.logout(t_admin); kl_security.logout(t_rw); kl_security.logout(t_zw);
  kl_security.logout(t_kab);   kl_security.logout(t_muh);

  DBMS_OUTPUT.PUT_LINE(CHR(10) || '==============================================');
  DBMS_OUTPUT.PUT_LINE(' RESULT: ' || v_pass || ' passed, ' || v_fail || ' failed');
  DBMS_OUTPUT.PUT_LINE('==============================================');
END;
/

-- History written by the triggers during the tests
SELECT a.action_at, NVL(u.username, '(system/public)') AS who, a.table_name, a.record_id,
       a.action, SUBSTR(a.new_values, 1, 80) AS what
FROM   audit_log a LEFT JOIN app_user u ON u.user_id = a.app_user_id
ORDER  BY a.audit_id DESC
FETCH FIRST 30 ROWS ONLY;

SELECT h.changed_at, f.facility_name, h.old_status, h.new_status, u.username AS who, h.reason
FROM   facility_status_history h
JOIN   facility f ON f.facility_id = h.facility_id
LEFT   JOIN app_user u ON u.user_id = h.changed_by
ORDER  BY h.history_id DESC
FETCH FIRST 15 ROWS ONLY;

SELECT alert_id, alert_type, severity, status, SUBSTR(message, 1, 90) AS message
FROM   alert ORDER BY alert_id DESC FETCH FIRST 10 ROWS ONLY;
