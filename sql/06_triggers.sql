-- 06: triggers. Two kinds: (a) rules that BLOCK an action, (b) automatic actions, plus the audit history.

-- (a) R1 90-day gap + R7 volume. Skipped for historical LOADED rows.
CREATE OR REPLACE TRIGGER trg_donation_rules
BEFORE INSERT ON donations
FOR EACH ROW
WHEN (NEW.source = 'ENTERED')
DECLARE
  l_last DATE;
BEGIN
  IF :NEW.volume_ml < pkg_rules.c_min_volume_ml OR :NEW.volume_ml > pkg_rules.c_max_volume_ml THEN
    RAISE_APPLICATION_ERROR(-20014, 'Donation volume ' || :NEW.volume_ml || ' ml is outside ' ||
      pkg_rules.c_min_volume_ml || '-' || pkg_rules.c_max_volume_ml || ' ml. (rule R7)');
  END IF;
  SELECT last_donation_date INTO l_last FROM donors WHERE donor_id = :NEW.donor_id;
  IF l_last IS NOT NULL AND :NEW.donation_date < l_last + pkg_rules.c_min_gap_days THEN
    RAISE_APPLICATION_ERROR(-20010, 'Donor must wait ' || pkg_rules.c_min_gap_days ||
      ' days between donations. Last donation: ' || TO_CHAR(l_last, 'DD-MON-YYYY') ||
      '. Next allowed: ' || TO_CHAR(l_last + pkg_rules.c_min_gap_days, 'DD-MON-YYYY') || '. (rule R1)');
  END IF;
END;
/

-- (a) R6 donor age 18-65 (only for new registrations; loaded data is cleaned by pkg_load)
CREATE OR REPLACE TRIGGER trg_donor_rules
BEFORE INSERT ON donors
FOR EACH ROW
WHEN (NEW.source = 'REGISTERED' AND NEW.birth_date IS NOT NULL)
DECLARE
  l_age NUMBER := TRUNC(MONTHS_BETWEEN(SYSDATE, :NEW.birth_date) / 12);
BEGIN
  IF l_age < pkg_rules.c_min_age OR l_age > pkg_rules.c_max_age THEN
    RAISE_APPLICATION_ERROR(-20013, 'Donor age ' || l_age || ' is outside ' || pkg_rules.c_min_age ||
      '-' || pkg_rules.c_max_age || '. (rule R6)');
  END IF;
END;
/

-- (a) R3 only an Admin can delete a donor, even from SQL Developer
CREATE OR REPLACE TRIGGER trg_donor_no_delete
BEFORE DELETE ON donors
FOR EACH ROW
BEGIN
  IF NVL(pkg_security.g_role, 'NONE') <> 'ADMIN' THEN
    RAISE_APPLICATION_ERROR(-20012, 'Only an Admin can delete a donor record. Use pkg_admin.delete_donor. (rule R3)');
  END IF;
END;
/

-- (a) R2 a hospital cannot request a blood type whose stock is zero
CREATE OR REPLACE TRIGGER trg_request_rules
BEFORE INSERT ON blood_requests
FOR EACH ROW
DECLARE
  l_stock NUMBER;
  l_code  blood_types.code%TYPE;
BEGIN
  SELECT NVL(SUM(units_available), 0) INTO l_stock FROM blood_stock
   WHERE hospital_id = :NEW.supplier_id AND blood_type_id = :NEW.blood_type_id;
  IF l_stock = 0 THEN
    SELECT code INTO l_code FROM blood_types WHERE blood_type_id = :NEW.blood_type_id;
    RAISE_APPLICATION_ERROR(-20011, 'Blood type ' || l_code || ' is out of stock. Request refused. (rule R2)');
  END IF;
END;
/

-- (b) AUTOMATIC ACTION 1: a verified donation becomes a blood unit and updates the donor's last donation date
CREATE OR REPLACE TRIGGER trg_donation_verified
AFTER UPDATE OF status ON donations
FOR EACH ROW
WHEN (OLD.status = 'PENDING' AND NEW.status = 'VERIFIED')
DECLARE
  l_bt NUMBER;
BEGIN
  SELECT blood_type_id INTO l_bt FROM donors WHERE donor_id = :NEW.donor_id;
  INSERT INTO blood_units (donation_id, blood_type_id, hospital_id, collected_on, expires_on)
  VALUES (:NEW.donation_id, l_bt, :NEW.hospital_id, :NEW.donation_date,
          :NEW.donation_date + pkg_rules.c_shelf_life_days);
  UPDATE donors SET last_donation_date = :NEW.donation_date WHERE donor_id = :NEW.donor_id;
END;
/

-- (b) AUTOMATIC ACTION 2: stock total follows the units (new unit +1, issued/expired -1)
CREATE OR REPLACE TRIGGER trg_unit_stock_sync
AFTER INSERT OR UPDATE OF status ON blood_units
FOR EACH ROW
DECLARE
  l_delta NUMBER := 0;
BEGIN
  IF INSERTING AND :NEW.status = 'AVAILABLE' THEN
    l_delta := 1;
  ELSIF UPDATING AND :OLD.status = 'AVAILABLE' AND :NEW.status <> 'AVAILABLE' THEN
    l_delta := -1;
  END IF;
  IF l_delta <> 0 THEN
    MERGE INTO blood_stock s
    USING (SELECT :NEW.hospital_id AS h, :NEW.blood_type_id AS b FROM dual) x
       ON (s.hospital_id = x.h AND s.blood_type_id = x.b)
     WHEN MATCHED THEN UPDATE SET s.units_available = s.units_available + l_delta, s.updated_at = SYSDATE
     WHEN NOT MATCHED THEN INSERT (hospital_id, blood_type_id, units_available)
                           VALUES (x.h, x.b, GREATEST(l_delta, 0));
  END IF;
END;
/

-- (b) AUTOMATIC ACTION 3: alert when stock falls to the critical level
CREATE OR REPLACE TRIGGER trg_stock_low_alert
AFTER UPDATE OF units_available ON blood_stock
FOR EACH ROW
WHEN (NEW.units_available <= NEW.critical_level AND OLD.units_available > OLD.critical_level)
DECLARE
  l_code blood_types.code%TYPE;
  l_abo  blood_types.abo_group%TYPE;
BEGIN
  SELECT code, abo_group INTO l_code, l_abo FROM blood_types WHERE blood_type_id = :NEW.blood_type_id;
  INSERT INTO alerts (alert_type, blood_type_id, abo_group, hospital_id, message)
  VALUES ('LOW_STOCK', :NEW.blood_type_id, l_abo, :NEW.hospital_id,
          'Blood type ' || l_code || ' is critically low: ' || :NEW.units_available ||
          ' unit(s) left (critical level ' || :NEW.critical_level || '). Donors needed.');
END;
/

-- (b) AUTOMATIC ACTION 4: an urgent/emergency request alerts donors of that blood type
CREATE OR REPLACE TRIGGER trg_request_urgent_alert
AFTER INSERT ON blood_requests
FOR EACH ROW
WHEN (NEW.urgency IN ('URGENT','EMERGENCY'))
DECLARE
  l_code blood_types.code%TYPE;
  l_abo  blood_types.abo_group%TYPE;
BEGIN
  SELECT code, abo_group INTO l_code, l_abo FROM blood_types WHERE blood_type_id = :NEW.blood_type_id;
  INSERT INTO alerts (alert_type, blood_type_id, abo_group, hospital_id, message)
  VALUES ('URGENT_REQUEST', :NEW.blood_type_id, l_abo, :NEW.hospital_id,
          :NEW.urgency || ' request for ' || :NEW.units_requested || ' unit(s) of ' || l_code || '.');
END;
/

-- (b) AUTOMATIC ACTION 5: fill the fulfilment time when a request is fulfilled
CREATE OR REPLACE TRIGGER trg_request_times
BEFORE UPDATE OF status ON blood_requests
FOR EACH ROW
WHEN (NEW.status = 'FULFILLED' AND OLD.status <> 'FULFILLED')
BEGIN
  :NEW.fulfilled_at := SYSDATE;
END;
/

-- HISTORY: who, what, when (application user comes from pkg_security, set at the start of every action)
CREATE OR REPLACE TRIGGER trg_audit_donors
AFTER INSERT OR UPDATE OR DELETE ON donors
FOR EACH ROW
BEGIN
  IF DELETING THEN
    pkg_audit.log_event('DELETE', 'DONORS', TO_CHAR(:OLD.donor_id), 'ref ' || :OLD.national_ref);
  ELSE
    pkg_audit.log_event(CASE WHEN INSERTING THEN 'INSERT' ELSE 'UPDATE' END, 'DONORS',
                        TO_CHAR(:NEW.donor_id), :NEW.status || ' last=' || TO_CHAR(:NEW.last_donation_date, 'YYYY-MM-DD'));
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_donations
AFTER INSERT OR UPDATE OR DELETE ON donations
FOR EACH ROW
BEGIN
  IF DELETING THEN
    pkg_audit.log_event('DELETE', 'DONATIONS', TO_CHAR(:OLD.donation_id), 'donor ' || :OLD.donor_id);
  ELSE
    pkg_audit.log_event(CASE WHEN INSERTING THEN 'INSERT' ELSE 'UPDATE' END, 'DONATIONS',
                        TO_CHAR(:NEW.donation_id), :NEW.status || ' ' || :NEW.volume_ml || 'ml');
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_requests
AFTER INSERT OR UPDATE ON blood_requests
FOR EACH ROW
BEGIN
  pkg_audit.log_event(CASE WHEN INSERTING THEN 'INSERT' ELSE 'UPDATE' END, 'BLOOD_REQUESTS',
                      TO_CHAR(:NEW.request_id), :NEW.status || ' ' || :NEW.units_requested || ' unit(s) ' || :NEW.urgency);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_users
AFTER INSERT OR UPDATE ON app_users
FOR EACH ROW
BEGIN
  pkg_audit.log_event(CASE WHEN INSERTING THEN 'INSERT' ELSE 'UPDATE' END, 'APP_USERS',
                      TO_CHAR(:NEW.user_id), :NEW.status);
END;
/
