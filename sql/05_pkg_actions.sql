-- 05: one package per kind of user. Every public procedure begins with pkg_security.require_role.

CREATE OR REPLACE PACKAGE pkg_donor AS
  FUNCTION  fn_gap_days RETURN NUMBER;   -- lets views read rule R1 (package constants are not visible to SQL)
  FUNCTION  fn_next_eligible(p_donor_id IN NUMBER) RETURN DATE;
  PROCEDURE register_donor(p_user_id IN NUMBER, p_national_ref IN VARCHAR2, p_full_name IN VARCHAR2,
                           p_gender IN VARCHAR2, p_birth_date IN DATE, p_blood_type IN VARCHAR2,
                           p_district IN VARCHAR2, p_phone IN VARCHAR2, p_donor_id OUT NUMBER);
  PROCEDURE record_donation(p_user_id IN NUMBER, p_donor_id IN NUMBER, p_hospital_id IN NUMBER,
                            p_volume_ml IN NUMBER, p_donation_date IN DATE DEFAULT SYSDATE,
                            p_donation_id OUT NUMBER);
  PROCEDURE verify_donation(p_user_id IN NUMBER, p_donation_id IN NUMBER);
  PROCEDURE reject_donation(p_user_id IN NUMBER, p_donation_id IN NUMBER);
END pkg_donor;
/

CREATE OR REPLACE PACKAGE BODY pkg_donor AS
  FUNCTION fn_gap_days RETURN NUMBER IS
  BEGIN
    RETURN pkg_rules.c_min_gap_days;
  END;

  FUNCTION fn_next_eligible(p_donor_id IN NUMBER) RETURN DATE IS
    l_last DATE;
  BEGIN
    SELECT last_donation_date INTO l_last FROM donors WHERE donor_id = p_donor_id;
    RETURN CASE WHEN l_last IS NULL THEN TRUNC(SYSDATE) ELSE l_last + pkg_rules.c_min_gap_days END;
  END;

  PROCEDURE register_donor(p_user_id IN NUMBER, p_national_ref IN VARCHAR2, p_full_name IN VARCHAR2,
                           p_gender IN VARCHAR2, p_birth_date IN DATE, p_blood_type IN VARCHAR2,
                           p_district IN VARCHAR2, p_phone IN VARCHAR2, p_donor_id OUT NUMBER) IS
    l_bt   NUMBER;
    l_dist NUMBER;
  BEGIN
    pkg_security.require_role(p_user_id, 'DONOR,BLOOD_OFFICER,ADMIN', 'register donors');
    BEGIN
      SELECT blood_type_id INTO l_bt FROM blood_types WHERE code = UPPER(TRIM(p_blood_type));
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20020, 'Unknown blood type "' || p_blood_type || '".');
    END;
    BEGIN
      SELECT district_id INTO l_dist FROM districts WHERE UPPER(district_name) = UPPER(TRIM(p_district));
    EXCEPTION WHEN NO_DATA_FOUND THEN l_dist := NULL;
    END;
    -- age rule R6 is enforced by trigger trg_donor_rules
    INSERT INTO donors (user_id, national_ref, full_name, gender, birth_date, blood_type_id, district_id, phone)
    VALUES (CASE WHEN pkg_security.g_role = 'DONOR' THEN p_user_id END,
            TRIM(p_national_ref), TRIM(p_full_name), UPPER(p_gender), p_birth_date, l_bt, l_dist, p_phone)
    RETURNING donor_id INTO p_donor_id;
    DBMS_OUTPUT.PUT_LINE('Donor registered (id ' || p_donor_id || ').');
  END register_donor;

  PROCEDURE record_donation(p_user_id IN NUMBER, p_donor_id IN NUMBER, p_hospital_id IN NUMBER,
                            p_volume_ml IN NUMBER, p_donation_date IN DATE DEFAULT SYSDATE,
                            p_donation_id OUT NUMBER) IS
    l_status donors.status%TYPE;
    l_n      NUMBER;
  BEGIN
    pkg_security.require_role(p_user_id, 'BLOOD_OFFICER,ADMIN', 'record donations');
    BEGIN
      SELECT status INTO l_status FROM donors WHERE donor_id = p_donor_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20020, 'Donor ' || p_donor_id || ' does not exist.');
    END;
    IF l_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20021, 'Donor ' || p_donor_id || ' is ' || l_status || ' and cannot donate.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM donations WHERE donor_id = p_donor_id AND status = 'PENDING';
    IF l_n > 0 THEN
      RAISE_APPLICATION_ERROR(-20018, 'Donor ' || p_donor_id || ' already has a donation waiting for verification.');
    END IF;
    -- rules R1 (90-day gap) and R7 (volume) are enforced by trigger trg_donation_rules
    INSERT INTO donations (donor_id, hospital_id, donation_date, volume_ml)
    VALUES (p_donor_id, p_hospital_id, TRUNC(NVL(p_donation_date, SYSDATE)), p_volume_ml)
    RETURNING donation_id INTO p_donation_id;
    DBMS_OUTPUT.PUT_LINE('Donation ' || p_donation_id || ' recorded. Status: PENDING verification.');
  END record_donation;

  PROCEDURE verify_donation(p_user_id IN NUMBER, p_donation_id IN NUMBER) IS
  BEGIN
    pkg_security.require_role(p_user_id, 'BLOOD_OFFICER,ADMIN', 'verify donations');
    UPDATE donations SET status = 'VERIFIED', verified_by = p_user_id, verified_at = SYSDATE
     WHERE donation_id = p_donation_id AND status = 'PENDING';
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20017, 'Donation ' || p_donation_id || ' not found or not pending.');
    END IF;
    pkg_audit.log_event('VERIFY', 'DONATIONS', TO_CHAR(p_donation_id), 'VERIFIED');
    DBMS_OUTPUT.PUT_LINE('Donation ' || p_donation_id || ' verified by ' || pkg_security.g_username || '. Stock updated.');
  END verify_donation;

  PROCEDURE reject_donation(p_user_id IN NUMBER, p_donation_id IN NUMBER) IS
  BEGIN
    pkg_security.require_role(p_user_id, 'BLOOD_OFFICER,ADMIN', 'reject donations');
    UPDATE donations SET status = 'REJECTED', verified_by = p_user_id, verified_at = SYSDATE
     WHERE donation_id = p_donation_id AND status = 'PENDING';
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20017, 'Donation ' || p_donation_id || ' not found or not pending.');
    END IF;
    pkg_audit.log_event('REJECT', 'DONATIONS', TO_CHAR(p_donation_id), 'REJECTED');
    DBMS_OUTPUT.PUT_LINE('Donation ' || p_donation_id || ' rejected.');
  END reject_donation;
END pkg_donor;
/

CREATE OR REPLACE PACKAGE pkg_hospital AS
  PROCEDURE create_request(p_user_id IN NUMBER, p_blood_type IN VARCHAR2, p_units IN NUMBER,
                           p_urgency IN VARCHAR2, p_request_id OUT NUMBER);
  PROCEDURE cancel_request(p_user_id IN NUMBER, p_request_id IN NUMBER);
  PROCEDURE record_transfusion(p_user_id IN NUMBER, p_request_id IN NUMBER, p_patient_ref IN VARCHAR2,
                               p_units IN NUMBER);
END pkg_hospital;
/

CREATE OR REPLACE PACKAGE BODY pkg_hospital AS
  PROCEDURE create_request(p_user_id IN NUMBER, p_blood_type IN VARCHAR2, p_units IN NUMBER,
                           p_urgency IN VARCHAR2, p_request_id OUT NUMBER) IS
    l_hosp NUMBER;
    l_sup  NUMBER;
    l_bt   NUMBER;
  BEGIN
    pkg_security.require_role(p_user_id, 'HOSPITAL_STAFF', 'request blood');
    l_hosp := pkg_security.user_hospital(p_user_id);
    IF l_hosp IS NULL THEN
      RAISE_APPLICATION_ERROR(-20020, 'Your account is not linked to a hospital.');
    END IF;
    BEGIN
      SELECT blood_type_id INTO l_bt FROM blood_types WHERE code = UPPER(TRIM(p_blood_type));
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20020, 'Unknown blood type "' || p_blood_type || '".');
    END;
    SELECT hospital_id INTO l_sup FROM hospitals WHERE hospital_type = 'BLOOD_BANK' FETCH FIRST 1 ROWS ONLY;
    -- rule R2 (zero stock) is enforced by trigger trg_request_rules
    INSERT INTO blood_requests (hospital_id, supplier_id, blood_type_id, units_requested, urgency, requested_by)
    VALUES (l_hosp, l_sup, l_bt, p_units, UPPER(p_urgency), p_user_id)
    RETURNING request_id INTO p_request_id;
    DBMS_OUTPUT.PUT_LINE('Request ' || p_request_id || ' sent. Status: PENDING.');
  END create_request;

  PROCEDURE cancel_request(p_user_id IN NUMBER, p_request_id IN NUMBER) IS
  BEGIN
    pkg_security.require_role(p_user_id, 'HOSPITAL_STAFF', 'cancel requests');
    UPDATE blood_requests SET status = 'CANCELLED'
     WHERE request_id = p_request_id AND status = 'PENDING' AND requested_by = p_user_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20017, 'Request ' || p_request_id || ' not found, not yours, or not pending.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Request ' || p_request_id || ' cancelled.');
  END cancel_request;

  PROCEDURE record_transfusion(p_user_id IN NUMBER, p_request_id IN NUMBER, p_patient_ref IN VARCHAR2,
                               p_units IN NUMBER) IS
    l_units  NUMBER;
    l_given  NUMBER;
    l_hosp   NUMBER;
  BEGIN
    pkg_security.require_role(p_user_id, 'HOSPITAL_STAFF', 'record transfusions');
    BEGIN
      SELECT units_requested, hospital_id INTO l_units, l_hosp
        FROM blood_requests WHERE request_id = p_request_id AND status = 'FULFILLED';
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20017, 'Request ' || p_request_id || ' is not a fulfilled request.');
    END;
    IF l_hosp <> pkg_security.user_hospital(p_user_id) THEN
      RAISE_APPLICATION_ERROR(-20002, 'Request ' || p_request_id || ' belongs to another hospital. (rule R5)');
    END IF;
    SELECT NVL(SUM(units_given), 0) INTO l_given FROM transfusions WHERE request_id = p_request_id;
    IF l_given + p_units > l_units THEN
      RAISE_APPLICATION_ERROR(-20019, 'Only ' || (l_units - l_given) || ' unit(s) of this request are left to record.');
    END IF;
    INSERT INTO transfusions (request_id, patient_ref, units_given, recorded_by)
    VALUES (p_request_id, p_patient_ref, p_units, p_user_id);
    pkg_audit.log_event('INSERT', 'TRANSFUSIONS', TO_CHAR(p_request_id), p_units || ' unit(s) for ' || p_patient_ref);
    DBMS_OUTPUT.PUT_LINE('Transfusion recorded for ' || p_patient_ref || '.');
  END record_transfusion;
END pkg_hospital;
/

CREATE OR REPLACE PACKAGE pkg_officer AS
  PROCEDURE approve_request(p_user_id IN NUMBER, p_request_id IN NUMBER);
  PROCEDURE reject_request(p_user_id IN NUMBER, p_request_id IN NUMBER, p_note IN VARCHAR2);
  PROCEDURE expire_old_units(p_user_id IN NUMBER);
END pkg_officer;
/

CREATE OR REPLACE PACKAGE BODY pkg_officer AS
  PROCEDURE approve_request(p_user_id IN NUMBER, p_request_id IN NUMBER) IS
    l_req   blood_requests%ROWTYPE;
    l_avail NUMBER;
    l_code  blood_types.code%TYPE;
  BEGIN
    pkg_security.require_role(p_user_id, 'BLOOD_OFFICER,ADMIN', 'approve requests');
    BEGIN
      SELECT * INTO l_req FROM blood_requests WHERE request_id = p_request_id FOR UPDATE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20017, 'Request ' || p_request_id || ' does not exist.');
    END;
    IF l_req.status <> 'PENDING' THEN
      RAISE_APPLICATION_ERROR(-20017, 'Request ' || p_request_id || ' is ' || l_req.status || ', not PENDING.');
    END IF;
    SELECT code INTO l_code FROM blood_types WHERE blood_type_id = l_req.blood_type_id;
    SELECT COUNT(*) INTO l_avail FROM blood_units
     WHERE hospital_id = l_req.supplier_id AND blood_type_id = l_req.blood_type_id
       AND status = 'AVAILABLE' AND expires_on >= TRUNC(SYSDATE);
    IF l_avail < l_req.units_requested THEN                                   -- rule R8
      RAISE_APPLICATION_ERROR(-20015, 'Only ' || l_avail || ' usable unit(s) of ' || l_code ||
                              ' in stock, ' || l_req.units_requested || ' requested. (rule R8)');
    END IF;
    -- issue oldest units first (FIFO by expiry date); trigger trg_unit_stock_sync lowers the stock
    UPDATE blood_units SET status = 'ISSUED', request_id = p_request_id
     WHERE unit_id IN (SELECT unit_id FROM blood_units
                        WHERE hospital_id = l_req.supplier_id AND blood_type_id = l_req.blood_type_id
                          AND status = 'AVAILABLE' AND expires_on >= TRUNC(SYSDATE)
                        ORDER BY expires_on, unit_id
                        FETCH FIRST l_req.units_requested ROWS ONLY);
    UPDATE blood_requests SET status = 'FULFILLED', decided_by = p_user_id, decided_at = SYSDATE
     WHERE request_id = p_request_id;
    pkg_audit.log_event('APPROVE', 'BLOOD_REQUESTS', TO_CHAR(p_request_id),
                        l_req.units_requested || ' unit(s) of ' || l_code || ' issued');
    DBMS_OUTPUT.PUT_LINE('Request ' || p_request_id || ' approved by ' || pkg_security.g_username ||
                         ': ' || l_req.units_requested || ' unit(s) of ' || l_code || ' issued.');
  END approve_request;

  PROCEDURE reject_request(p_user_id IN NUMBER, p_request_id IN NUMBER, p_note IN VARCHAR2) IS
  BEGIN
    pkg_security.require_role(p_user_id, 'BLOOD_OFFICER,ADMIN', 'reject requests');
    UPDATE blood_requests SET status = 'REJECTED', decided_by = p_user_id, decided_at = SYSDATE,
           decision_note = SUBSTR(p_note, 1, 200)
     WHERE request_id = p_request_id AND status = 'PENDING';
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20017, 'Request ' || p_request_id || ' not found or not pending.');
    END IF;
    pkg_audit.log_event('REJECT', 'BLOOD_REQUESTS', TO_CHAR(p_request_id), p_note);
    DBMS_OUTPUT.PUT_LINE('Request ' || p_request_id || ' rejected.');
  END reject_request;

  PROCEDURE expire_old_units(p_user_id IN NUMBER) IS
  BEGIN
    pkg_security.require_role(p_user_id, 'BLOOD_OFFICER,ADMIN', 'expire units');
    UPDATE blood_units SET status = 'EXPIRED' WHERE status = 'AVAILABLE' AND expires_on < TRUNC(SYSDATE);
    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' unit(s) marked EXPIRED and removed from stock.');
    pkg_audit.log_event('EXPIRE', 'BLOOD_UNITS', NULL, SQL%ROWCOUNT || ' unit(s)');
  END expire_old_units;
END pkg_officer;
/

CREATE OR REPLACE PACKAGE pkg_admin AS
  PROCEDURE create_user(p_admin_id IN NUMBER, p_username IN VARCHAR2, p_full_name IN VARCHAR2,
                        p_role_name IN VARCHAR2, p_hospital_id IN NUMBER, p_user_id OUT NUMBER);
  PROCEDURE set_user_status(p_admin_id IN NUMBER, p_user_id IN NUMBER, p_status IN VARCHAR2);
  PROCEDURE delete_donor(p_admin_id IN NUMBER, p_donor_id IN NUMBER);   -- rule R3
END pkg_admin;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin AS
  PROCEDURE create_user(p_admin_id IN NUMBER, p_username IN VARCHAR2, p_full_name IN VARCHAR2,
                        p_role_name IN VARCHAR2, p_hospital_id IN NUMBER, p_user_id OUT NUMBER) IS
    l_role NUMBER;
  BEGIN
    pkg_security.require_role(p_admin_id, 'ADMIN', 'create users');
    BEGIN
      SELECT role_id INTO l_role FROM roles WHERE role_name = UPPER(p_role_name);
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20020, 'Unknown role "' || p_role_name || '".');
    END;
    INSERT INTO app_users (username, full_name, role_id, hospital_id)
    VALUES (LOWER(TRIM(p_username)), p_full_name, l_role, p_hospital_id)
    RETURNING user_id INTO p_user_id;
    DBMS_OUTPUT.PUT_LINE('User ' || p_username || ' created (id ' || p_user_id || ').');
  END create_user;

  PROCEDURE set_user_status(p_admin_id IN NUMBER, p_user_id IN NUMBER, p_status IN VARCHAR2) IS
  BEGIN
    pkg_security.require_role(p_admin_id, 'ADMIN', 'change account status');
    UPDATE app_users SET status = UPPER(p_status) WHERE user_id = p_user_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20016, 'Unknown user id ' || p_user_id || '.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('User ' || p_user_id || ' is now ' || UPPER(p_status) || '.');
  END set_user_status;

  PROCEDURE delete_donor(p_admin_id IN NUMBER, p_donor_id IN NUMBER) IS
  BEGIN
    pkg_security.require_role(p_admin_id, 'ADMIN', 'delete donors');
    DELETE FROM donors WHERE donor_id = p_donor_id;   -- trigger trg_donor_no_delete double-checks the role
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20017, 'Donor ' || p_donor_id || ' not found.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Donor ' || p_donor_id || ' deleted.');
    pkg_security.clear_user;
  END delete_donor;
END pkg_admin;
/

CREATE OR REPLACE PACKAGE pkg_forecast AS
  PROCEDURE raise_forecast_alerts(p_user_id IN NUMBER);
END pkg_forecast;
/

CREATE OR REPLACE PACKAGE BODY pkg_forecast AS
  -- Uses the Python forecast (average donations per day, per ABO group): warn when the next forecast
  -- month is more than c_forecast_drop_pct below the usual level.
  PROCEDURE raise_forecast_alerts(p_user_id IN NUMBER) IS
    l_n NUMBER := 0;
  BEGIN
    pkg_security.require_role(p_user_id, 'BLOOD_OFFICER,ADMIN', 'raise forecast alerts');
    FOR r IN (SELECT f.abo_group, f.predicted_avg_daily, f.historical_avg_daily, f.forecast_month
                FROM donation_forecast f
               WHERE f.forecast_month = (SELECT MIN(forecast_month) FROM donation_forecast)
                 AND f.historical_avg_daily > 0
                 AND f.predicted_avg_daily < f.historical_avg_daily * (1 - pkg_rules.c_forecast_drop_pct / 100)) LOOP
      INSERT INTO alerts (alert_type, abo_group, message)
      VALUES ('FORECAST_LOW', r.abo_group,
              'Donations of group ' || r.abo_group || ' are forecast at ' || r.predicted_avg_daily ||
              ' per day for ' || TO_CHAR(r.forecast_month, 'Mon YYYY', 'NLS_DATE_LANGUAGE=ENGLISH') ||
              ', more than ' || pkg_rules.c_forecast_drop_pct || '% below the usual ' ||
              r.historical_avg_daily || ' per day.');
      l_n := l_n + 1;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(l_n || ' forecast alert(s) created.');
  END raise_forecast_alerts;
END pkg_forecast;
/
