-- MindCheck Rwanda - 06_triggers.sql (run after 01-03)
-- Automatic actions: severe-result alert, auto case, safety-item alert,
-- case rules, inactive-user block, and audit history.

CREATE OR REPLACE FUNCTION is_serious_band (p_band_id NUMBER) RETURN NUMBER IS
  v NUMBER;
BEGIN
  SELECT COUNT(*) INTO v FROM severity_bands
   WHERE band_id = p_band_id AND band_name IN ('SEVERE','EXTREMELY SEVERE');
  RETURN v;
END;
/

-- 1. Alert when any score is severe or extremely severe
CREATE OR REPLACE TRIGGER trg_results_alert
AFTER INSERT ON results FOR EACH ROW
BEGIN
  IF is_serious_band(:NEW.dep_band_id) + is_serious_band(:NEW.anx_band_id)
     + is_serious_band(:NEW.str_band_id) > 0 THEN
    INSERT INTO alerts (screening_id, alert_type, alert_message)
    VALUES (:NEW.screening_id, 'SEVERE_RESULT',
            'A screening has a severe or extremely severe score. Please review the case.');
  END IF;
END;
/

-- 2. Open a case automatically for the same situation
CREATE OR REPLACE TRIGGER trg_results_case
AFTER INSERT ON results FOR EACH ROW
BEGIN
  IF is_serious_band(:NEW.dep_band_id) + is_serious_band(:NEW.anx_band_id)
     + is_serious_band(:NEW.str_band_id) > 0 THEN
    BEGIN
      INSERT INTO cases (screening_id) VALUES (:NEW.screening_id);
    EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL;   -- case already exists
    END;
  END IF;
END;
/

-- 3. Safety item: a high answer to item 38 raises an alert and a case at once.
--    VERIFY item 38 against your dataset codebook ("life wasn't worthwhile").
CREATE OR REPLACE TRIGGER trg_answers_safety
AFTER INSERT ON answers FOR EACH ROW
WHEN (NEW.question_no = 38 AND NEW.answer_value >= 2)
BEGIN
  INSERT INTO alerts (screening_id, alert_type, alert_message)
  VALUES (:NEW.screening_id, 'SAFETY_ITEM',
          'URGENT: the person gave a high answer on the item about life not being worthwhile.');
  BEGIN
    INSERT INTO cases (screening_id) VALUES (:NEW.screening_id);
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL;
  END;
END;
/

-- 4. Case rules: no changes after closing, counsellor required, note before close
CREATE OR REPLACE TRIGGER trg_cases_rules
BEFORE UPDATE ON cases FOR EACH ROW
DECLARE
  v_notes NUMBER;
BEGIN
  IF :OLD.status = 'CLOSED' THEN
    RAISE_APPLICATION_ERROR(-20012, 'A closed case cannot be changed.');
  END IF;
  IF :NEW.status IN ('IN_PROGRESS','CLOSED') AND :NEW.counsellor_id IS NULL THEN
    RAISE_APPLICATION_ERROR(-20014, 'A case needs an assigned counsellor first.');
  END IF;
  IF :NEW.status = 'CLOSED' THEN
    SELECT COUNT(*) INTO v_notes FROM counsellor_notes WHERE case_id = :OLD.case_id;
    IF v_notes = 0 THEN
      RAISE_APPLICATION_ERROR(-20013, 'Add at least one counsellor note before closing the case.');
    END IF;
    :NEW.closed_at := SYSTIMESTAMP;
  END IF;
END;
/

-- 5. Block new screenings for inactive users (dataset rows have no user, so they pass)
CREATE OR REPLACE TRIGGER trg_screenings_active
BEFORE INSERT ON screenings FOR EACH ROW
DECLARE
  v_active users.is_active%TYPE;
BEGIN
  SELECT u.is_active INTO v_active
    FROM respondents r JOIN users u ON u.user_id = r.user_id
   WHERE r.respondent_id = :NEW.respondent_id;
  IF v_active <> 'Y' THEN
    RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. No action is allowed.');
  END IF;
EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
END;
/

-- 6. History: who changed what and when (cases and users)
CREATE OR REPLACE TRIGGER trg_cases_audit
AFTER INSERT OR UPDATE ON cases FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, record_id, action, old_value, new_value, changed_by)
  VALUES ('CASES', :NEW.case_id,
          CASE WHEN INSERTING THEN 'INSERT' ELSE 'UPDATE' END,
          CASE WHEN UPDATING THEN 'status=' || :OLD.status || ', counsellor=' || :OLD.counsellor_id END,
          'status=' || :NEW.status || ', counsellor=' || :NEW.counsellor_id,
          NVL(SYS_CONTEXT('USERENV','CLIENT_IDENTIFIER'), USER));
END;
/

CREATE OR REPLACE TRIGGER trg_users_audit
AFTER UPDATE OF is_active, role_id ON users FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, record_id, action, old_value, new_value, changed_by)
  VALUES ('USERS', :NEW.user_id, 'UPDATE',
          'active=' || :OLD.is_active || ', role=' || :OLD.role_id,
          'active=' || :NEW.is_active || ', role=' || :NEW.role_id,
          NVL(SYS_CONTEXT('USERENV','CLIENT_IDENTIFIER'), USER));
END;
/
SHOW ERRORS
