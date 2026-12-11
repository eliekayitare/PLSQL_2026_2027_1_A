/* =====================================================================
   Kliniki360 - 07_triggers.sql
   AUTOMATIC ACTIONS (project rule 5) - each reacts to a real event
   ---------------------------------------------------------------------
   A1 trg_creq_apply ........ request APPROVED  -> change applied to FACILITY
                              (new facility created / updated / closed)    [status update]
   A2 trg_creq_lock ......... decided request changed again -> BLOCKED      [blocking]
   A3 trg_facility_no_delete  DELETE on FACILITY -> BLOCKED (rule 6)        [blocking]
   A4 trg_report_thresholds . 3+ open reports in 30 days -> facility
                              UNDER_REVIEW + HIGH alert, and back to OPEN
                              when all reports are resolved                 [alert + status]
   A5 trg_report_due ........ new report -> due_at = created + 14 days      [calculated value]
   A6 trg_report_escalated .. report ESCALATED -> REPORT_OVERDUE alert      [alert]
   A7 trg_facility_clean .... name cleaned, location_status computed,
                              updated_by/at filled                          [calculated value]
   A8 trg_facility_region_total  region facility_count kept up to date      [total]
   A9 trg_creq_new_alert .... new request -> CHANGE_PENDING alert           [notification]
   A10 trg_forecast_low_density  chosen forecast below limit -> alert       [alert when limit crossed]

   HISTORY (project rule 6): who, what, when
   ---------------------------------------------------------------------
   H1 trg_facility_status_history  every status change -> FACILITY_STATUS_HISTORY
   H2..H7 trg_*_audit  FACILITY, CHANGE_REQUEST (APPROVE/REJECT), CITIZEN_REPORT
                       (RESOLVE/ESCALATE), APP_USER (no passwords), USER_SCOPE,
                       FACILITY_SERVICE, ALERT  -> AUDIT_LOG
   The user is taken from KL_CTX (set by kl_security.require_role), so the
   log names the Kliniki360 user, not just the database account.

   During the bulk load (kl_ctx.g_bulk_load = TRUE) row triggers on
   FACILITY skip their work: the load writes one LOAD entry instead of
   98,000 audit rows, and recomputes the totals itself.
   ===================================================================== */

SET DEFINE OFF

-- Approved NEW_FACILITY requests keep the id of the facility they created
-- (same change as in 01_create_tables.sql, for databases built before it).
ALTER TABLE change_request DROP CONSTRAINT ck_creq_target;
ALTER TABLE change_request ADD CONSTRAINT ck_creq_target CHECK (
      (request_type = 'NEW_FACILITY' AND (facility_id IS NULL OR status = 'APPROVED'))
   OR (request_type <> 'NEW_FACILITY' AND facility_id IS NOT NULL));

/* ---------------------------------------------------------------------
   Audit helper
   --------------------------------------------------------------------- */
CREATE OR REPLACE PACKAGE kl_audit AS
  PROCEDURE log (p_table VARCHAR2, p_record VARCHAR2, p_action VARCHAR2,
                 p_old VARCHAR2 DEFAULT NULL, p_new VARCHAR2 DEFAULT NULL);
  -- 'name: old -> new; ' when the value changed, otherwise ''
  FUNCTION diff (p_name VARCHAR2, p_old VARCHAR2, p_new VARCHAR2) RETURN VARCHAR2;
END kl_audit;
/

CREATE OR REPLACE PACKAGE BODY kl_audit AS
  PROCEDURE log (p_table VARCHAR2, p_record VARCHAR2, p_action VARCHAR2,
                 p_old VARCHAR2 DEFAULT NULL, p_new VARCHAR2 DEFAULT NULL) IS
  BEGIN
    INSERT INTO audit_log (table_name, record_id, action, old_values, new_values, app_user_id)
    VALUES (p_table, p_record, p_action, SUBSTR(p_old, 1, 4000), SUBSTR(p_new, 1, 4000),
            kl_ctx.current_user_id);
  END log;

  FUNCTION diff (p_name VARCHAR2, p_old VARCHAR2, p_new VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF (p_old IS NULL AND p_new IS NULL) OR p_old = p_new THEN
      RETURN NULL;
    END IF;
    RETURN p_name || ': ' || NVL(p_old, '(empty)') || ' -> ' || NVL(p_new, '(empty)') || '; ';
  END diff;
END kl_audit;
/

/* =====================================================================
   FACILITY
   ===================================================================== */

-- A7: clean name, compute location_status, fill who/when
CREATE OR REPLACE TRIGGER trg_facility_clean
BEFORE INSERT OR UPDATE ON facility
FOR EACH ROW
BEGIN
  IF kl_ctx.is_bulk_load THEN RETURN; END IF;

  :NEW.facility_name := kl_util.clean_text(:NEW.facility_name);

  IF :NEW.latitude IS NULL THEN
    :NEW.location_status := 'MISSING';
  ELSIF INSERTING
     OR NVL(:OLD.latitude, 999)  <> :NEW.latitude
     OR NVL(:OLD.longitude, 999) <> :NEW.longitude THEN
    :NEW.location_status := 'OK';          -- new or corrected coordinates
  END IF;

  IF INSERTING THEN
    :NEW.created_by := NVL(:NEW.created_by, kl_ctx.current_user_id);
  ELSE
    :NEW.updated_at := CAST(SYSTIMESTAMP AS TIMESTAMP);
    :NEW.updated_by := kl_ctx.current_user_id;
  END IF;
END;
/

-- A3: facilities are never deleted (rule 6)
CREATE OR REPLACE TRIGGER trg_facility_no_delete
BEFORE DELETE ON facility
FOR EACH ROW
BEGIN
  RAISE_APPLICATION_ERROR(-20017, 'Facilities are never deleted (facility #' || :OLD.facility_id
    || '). Submit a closure request instead: closed facilities are kept for history and reports.');
END;
/

-- A8: keep ADMIN1_REGION.facility_count up to date
CREATE OR REPLACE TRIGGER trg_facility_region_total
AFTER INSERT OR UPDATE OF admin1_id ON facility
FOR EACH ROW
BEGIN
  IF kl_ctx.is_bulk_load THEN RETURN; END IF;
  IF UPDATING THEN
    UPDATE admin1_region SET facility_count = facility_count - 1 WHERE admin1_id = :OLD.admin1_id;
  END IF;
  UPDATE admin1_region SET facility_count = facility_count + 1 WHERE admin1_id = :NEW.admin1_id;
END;
/

-- H1: every status change, with who and why
CREATE OR REPLACE TRIGGER trg_facility_status_history
AFTER INSERT OR UPDATE OF status ON facility
FOR EACH ROW
DECLARE
  -- INSERTING / UPDATING cannot be used inside a SQL statement,
  -- so the values are worked out in PL/SQL first.
  v_old    facility.status%TYPE;
  v_reason VARCHAR2(400 CHAR);
BEGIN
  IF kl_ctx.is_bulk_load THEN RETURN; END IF;
  IF INSERTING THEN
    v_old    := NULL;
    v_reason := NVL(kl_ctx.g_reason, 'Facility created');
  ELSIF :OLD.status <> :NEW.status THEN
    v_old    := :OLD.status;
    v_reason := NVL(kl_ctx.g_reason, 'Status changed');
  ELSE
    RETURN;                                   -- status did not really change
  END IF;

  INSERT INTO facility_status_history (facility_id, old_status, new_status, changed_by, reason)
  VALUES (:NEW.facility_id, v_old, :NEW.status, kl_ctx.current_user_id, v_reason);
END;
/

-- H2: audit of facility changes
CREATE OR REPLACE TRIGGER trg_facility_audit
AFTER INSERT OR UPDATE ON facility
FOR EACH ROW
DECLARE
  v_changes VARCHAR2(4000);
BEGIN
  IF kl_ctx.is_bulk_load THEN RETURN; END IF;
  IF INSERTING THEN
    kl_audit.log('FACILITY', :NEW.facility_id, 'INSERT', NULL,
      'name=' || :NEW.facility_name || '; admin1=' || :NEW.admin1_id || '; type=' || :NEW.type_id
      || '; owner=' || :NEW.ownership_id || '; lat=' || :NEW.latitude || '; lon=' || :NEW.longitude
      || '; status=' || :NEW.status);
  ELSE
    v_changes := kl_audit.diff('name',   :OLD.facility_name, :NEW.facility_name)
              || kl_audit.diff('admin1', :OLD.admin1_id,     :NEW.admin1_id)
              || kl_audit.diff('type',   :OLD.type_id,       :NEW.type_id)
              || kl_audit.diff('owner',  :OLD.ownership_id,  :NEW.ownership_id)
              || kl_audit.diff('lat',    :OLD.latitude,      :NEW.latitude)
              || kl_audit.diff('lon',    :OLD.longitude,     :NEW.longitude)
              || kl_audit.diff('status', :OLD.status,        :NEW.status)
              || kl_audit.diff('location_status', :OLD.location_status, :NEW.location_status);
    IF v_changes IS NOT NULL THEN
      kl_audit.log('FACILITY', :NEW.facility_id, 'UPDATE', NULL, v_changes);
    END IF;
  END IF;
END;
/

/* =====================================================================
   CHANGE_REQUEST
   ===================================================================== */

-- A2: a decided request can never be changed again
CREATE OR REPLACE TRIGGER trg_creq_lock
BEFORE UPDATE ON change_request
FOR EACH ROW
WHEN (OLD.status <> 'PENDING')
BEGIN
  RAISE_APPLICATION_ERROR(-20016, 'Request #' || :OLD.request_id || ' was already '
    || LOWER(:OLD.status) || ' and cannot be changed.');
END;
/

-- A1: when a request is approved, the change is applied to FACILITY
CREATE OR REPLACE TRIGGER trg_creq_apply
BEFORE UPDATE OF status ON change_request
FOR EACH ROW
WHEN (OLD.status = 'PENDING' AND NEW.status = 'APPROVED')
DECLARE
  v_fid NUMBER;
BEGIN
  IF :NEW.request_type = 'NEW_FACILITY' THEN
    kl_ctx.g_reason := 'Created by approved request #' || :NEW.request_id;
    INSERT INTO facility (admin1_id, type_id, ownership_id, coord_source_id, facility_name,
                          latitude, longitude, status, data_source, created_by)
    VALUES (:NEW.new_admin1_id, :NEW.new_type_id, :NEW.new_ownership_id, :NEW.new_coord_source_id,
            :NEW.new_facility_name, :NEW.new_latitude, :NEW.new_longitude,
            'OPEN', 'KLINIKI360', :NEW.requested_by)
    RETURNING facility_id INTO v_fid;
    :NEW.facility_id := v_fid;        -- the request now points to the facility it created

  ELSIF :NEW.request_type = 'UPDATE_FACILITY' THEN
    kl_ctx.g_reason := 'Updated by approved request #' || :NEW.request_id;
    UPDATE facility
    SET    facility_name   = NVL(:NEW.new_facility_name, facility_name),
           admin1_id       = NVL(:NEW.new_admin1_id, admin1_id),
           type_id         = NVL(:NEW.new_type_id, type_id),
           ownership_id    = NVL(:NEW.new_ownership_id, ownership_id),
           latitude        = CASE WHEN :NEW.new_latitude IS NOT NULL THEN :NEW.new_latitude ELSE latitude END,
           longitude       = CASE WHEN :NEW.new_latitude IS NOT NULL THEN :NEW.new_longitude ELSE longitude END,
           coord_source_id = NVL(:NEW.new_coord_source_id, coord_source_id)
    WHERE  facility_id = :NEW.facility_id;

  ELSIF :NEW.request_type = 'CLOSE_FACILITY' THEN
    kl_ctx.g_reason := 'Closed by approved request #' || :NEW.request_id || ': ' || :NEW.reason;
    UPDATE facility SET status = 'CLOSED' WHERE facility_id = :NEW.facility_id;
  END IF;
  kl_ctx.g_reason := NULL;
END;
/

-- A9: a new request notifies the officers of that area
CREATE OR REPLACE TRIGGER trg_creq_new_alert
AFTER INSERT ON change_request
FOR EACH ROW
DECLARE
  v_country NUMBER;
BEGIN
  IF :NEW.facility_id IS NULL THEN
    SELECT country_id INTO v_country FROM admin1_region WHERE admin1_id = :NEW.new_admin1_id;
  END IF;
  INSERT INTO alert (alert_type, severity, facility_id, country_id, message)
  VALUES ('CHANGE_PENDING', 'LOW', :NEW.facility_id, v_country,
          SUBSTR('Request #' || :NEW.request_id || ' (' || LOWER(REPLACE(:NEW.request_type, '_', ' '))
                 || NVL2(:NEW.new_facility_name, ': ' || :NEW.new_facility_name, '')
                 || ') is waiting for approval.', 1, 400));
END;
/

-- H3: audit of requests and decisions
CREATE OR REPLACE TRIGGER trg_creq_audit
AFTER INSERT OR UPDATE ON change_request
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    kl_audit.log('CHANGE_REQUEST', :NEW.request_id, 'INSERT', NULL,
      'type=' || :NEW.request_type || '; facility=' || :NEW.facility_id
      || '; name=' || :NEW.new_facility_name || '; reason=' || :NEW.reason);
  ELSIF :OLD.status <> :NEW.status THEN
    kl_audit.log('CHANGE_REQUEST', :NEW.request_id,
      CASE :NEW.status WHEN 'APPROVED' THEN 'APPROVE' ELSE 'REJECT' END,
      'status=' || :OLD.status,
      'status=' || :NEW.status || '; facility=' || :NEW.facility_id || '; comment=' || :NEW.review_comment);
  END IF;
END;
/

/* =====================================================================
   CITIZEN_REPORT
   ===================================================================== */

-- A5: deadline = created + REPORT_RESOLVE_DAYS (rule 8)
CREATE OR REPLACE TRIGGER trg_report_due
BEFORE INSERT ON citizen_report
FOR EACH ROW
BEGIN
  :NEW.created_at := NVL(:NEW.created_at, CAST(SYSTIMESTAMP AS TIMESTAMP));
  :NEW.due_at := :NEW.created_at + NUMTODSINTERVAL(kl_util.setting('REPORT_RESOLVE_DAYS'), 'DAY');
END;
/

-- A4: threshold on open reports -> UNDER_REVIEW + alert, and back to OPEN.
-- Compound trigger: rows are collected, then counted after the statement,
-- which avoids the "mutating table" error.
CREATE OR REPLACE TRIGGER trg_report_thresholds
FOR INSERT OR UPDATE OF status ON citizen_report
COMPOUND TRIGGER
  TYPE t_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
  g_fac t_ids;

  AFTER EACH ROW IS
  BEGIN
    g_fac(g_fac.COUNT + 1) := :NEW.facility_id;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
    v_limit  NUMBER := kl_util.setting('REPORT_ALERT_COUNT');
    v_days   NUMBER := kl_util.setting('REPORT_ALERT_DAYS');
    v_recent NUMBER;
    v_open   NUMBER;
    v_status facility.status%TYPE;
    v_name   facility.facility_name%TYPE;
    v_alerts NUMBER;
  BEGIN
    FOR i IN 1 .. g_fac.COUNT LOOP
      SELECT status, facility_name INTO v_status, v_name FROM facility WHERE facility_id = g_fac(i);

      SELECT COUNT(CASE WHEN created_at >= CAST(SYSTIMESTAMP AS TIMESTAMP) - NUMTODSINTERVAL(v_days, 'DAY') THEN 1 END),
             COUNT(*)
      INTO   v_recent, v_open
      FROM   citizen_report
      WHERE  facility_id = g_fac(i) AND status IN ('OPEN', 'ESCALATED');

      IF v_status = 'OPEN' AND v_recent >= v_limit THEN
        kl_ctx.g_reason := v_recent || ' open citizen reports in ' || v_days || ' days';
        UPDATE facility SET status = 'UNDER_REVIEW' WHERE facility_id = g_fac(i);

        SELECT COUNT(*) INTO v_alerts FROM alert
        WHERE facility_id = g_fac(i) AND alert_type = 'REPORT_THRESHOLD' AND status = 'NEW';
        IF v_alerts = 0 THEN
          INSERT INTO alert (alert_type, severity, facility_id, message)
          VALUES ('REPORT_THRESHOLD', 'HIGH', g_fac(i),
                  SUBSTR(v_name || ' has ' || v_recent || ' open citizen reports in the last '
                         || v_days || ' days and is now UNDER REVIEW.', 1, 400));
        END IF;

      ELSIF v_status = 'UNDER_REVIEW' AND v_open = 0 THEN
        kl_ctx.g_reason := 'All citizen reports resolved';
        UPDATE facility SET status = 'OPEN' WHERE facility_id = g_fac(i);
      END IF;
    END LOOP;
    kl_ctx.g_reason := NULL;
    g_fac.DELETE;
  END AFTER STATEMENT;
END trg_report_thresholds;
/

-- A6: an escalated report raises a HIGH alert
CREATE OR REPLACE TRIGGER trg_report_escalated
AFTER UPDATE OF status ON citizen_report
FOR EACH ROW
WHEN (NEW.status = 'ESCALATED' AND OLD.status <> 'ESCALATED')
BEGIN
  INSERT INTO alert (alert_type, severity, facility_id, message)
  VALUES ('REPORT_OVERDUE', 'HIGH', :NEW.facility_id,
          'Citizen report #' || :NEW.report_id || ' was not resolved by '
          || TO_CHAR(:NEW.due_at, 'YYYY-MM-DD') || ' and has been escalated.');
END;
/

-- H4: audit of reports
CREATE OR REPLACE TRIGGER trg_report_audit
AFTER INSERT OR UPDATE ON citizen_report
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    kl_audit.log('CITIZEN_REPORT', :NEW.report_id, 'INSERT', NULL,
      'facility=' || :NEW.facility_id || '; type=' || :NEW.report_type || '; channel=' || :NEW.channel);
  ELSIF :OLD.status <> :NEW.status THEN
    kl_audit.log('CITIZEN_REPORT', :NEW.report_id,
      CASE :NEW.status WHEN 'RESOLVED' THEN 'RESOLVE' WHEN 'ESCALATED' THEN 'ESCALATE' ELSE 'UPDATE' END,
      'status=' || :OLD.status, 'status=' || :NEW.status || '; note=' || :NEW.resolution_note);
  END IF;
END;
/

/* =====================================================================
   USERS, SCOPE, SERVICES, ALERTS (history)
   ===================================================================== */

-- H5: users (password hash and salt are never written to the log)
CREATE OR REPLACE TRIGGER trg_user_audit
AFTER INSERT OR UPDATE ON app_user
FOR EACH ROW
DECLARE
  v_changes VARCHAR2(4000);
BEGIN
  IF INSERTING THEN
    kl_audit.log('APP_USER', :NEW.user_id, 'INSERT', NULL,
      'username=' || :NEW.username || '; role=' || :NEW.role_id || '; facility=' || :NEW.facility_id
      || '; active=' || :NEW.is_active);
  ELSE
    v_changes := kl_audit.diff('active',    :OLD.is_active,   :NEW.is_active)
              || kl_audit.diff('role',      :OLD.role_id,     :NEW.role_id)
              || kl_audit.diff('facility',  :OLD.facility_id, :NEW.facility_id)
              || kl_audit.diff('full_name', :OLD.full_name,   :NEW.full_name)
              || kl_audit.diff('locked_until', TO_CHAR(:OLD.locked_until, 'YYYY-MM-DD HH24:MI'),
                                               TO_CHAR(:NEW.locked_until, 'YYYY-MM-DD HH24:MI'))
              || CASE WHEN :OLD.password_hash <> :NEW.password_hash THEN 'password changed; ' END;
    IF v_changes IS NOT NULL THEN
      kl_audit.log('APP_USER', :NEW.user_id, 'UPDATE', NULL, v_changes);
    END IF;
  END IF;
END;
/

-- H6: areas given to users
CREATE OR REPLACE TRIGGER trg_scope_audit
AFTER INSERT OR DELETE ON user_scope
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    kl_audit.log('USER_SCOPE', :NEW.scope_id, 'INSERT', NULL,
      'user=' || :NEW.user_id || '; country=' || :NEW.country_id || '; admin1=' || :NEW.admin1_id);
  ELSE
    kl_audit.log('USER_SCOPE', :OLD.scope_id, 'DELETE',
      'user=' || :OLD.user_id || '; country=' || :OLD.country_id || '; admin1=' || :OLD.admin1_id, NULL);
  END IF;
END;
/

-- H7: services added, confirmed or removed
CREATE OR REPLACE TRIGGER trg_service_audit
AFTER INSERT OR UPDATE OR DELETE ON facility_service
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    kl_audit.log('FACILITY_SERVICE', :NEW.facility_id || '/' || :NEW.service_id, 'INSERT', NULL,
      'confirmed_on=' || TO_CHAR(:NEW.confirmed_on, 'YYYY-MM-DD'));
  ELSIF UPDATING THEN
    kl_audit.log('FACILITY_SERVICE', :NEW.facility_id || '/' || :NEW.service_id, 'UPDATE',
      'confirmed_on=' || TO_CHAR(:OLD.confirmed_on, 'YYYY-MM-DD'),
      'confirmed_on=' || TO_CHAR(:NEW.confirmed_on, 'YYYY-MM-DD'));
  ELSE
    kl_audit.log('FACILITY_SERVICE', :OLD.facility_id || '/' || :OLD.service_id, 'DELETE',
      'confirmed_on=' || TO_CHAR(:OLD.confirmed_on, 'YYYY-MM-DD'), NULL);
  END IF;
END;
/

-- H8: alert decisions
CREATE OR REPLACE TRIGGER trg_alert_audit
AFTER UPDATE OF status ON alert
FOR EACH ROW
BEGIN
  kl_audit.log('ALERT', :NEW.alert_id, 'UPDATE', 'status=' || :OLD.status, 'status=' || :NEW.status);
END;
/

/* =====================================================================
   PREDICTION
   ===================================================================== */

-- A10: the chosen forecast crosses the density limit -> alert for that country
CREATE OR REPLACE TRIGGER trg_forecast_low_density
AFTER INSERT OR UPDATE OF is_chosen ON coverage_forecast
FOR EACH ROW
WHEN (NEW.is_chosen = 'Y')
DECLARE
  v_limit NUMBER := kl_util.setting('DENSITY_ALERT_PER_10K');
  v_name  country.country_name%TYPE;
BEGIN
  IF :NEW.facilities_per_10k < v_limit THEN
    SELECT country_name INTO v_name FROM country WHERE country_id = :NEW.country_id;
    INSERT INTO alert (alert_type, severity, country_id, message)
    VALUES ('LOW_DENSITY_FORECAST', 'MEDIUM', :NEW.country_id,
            SUBSTR(v_name || ': forecast ' || TO_CHAR(:NEW.facilities_per_10k, 'FM990.00')
                   || ' public facilities per 10,000 people in ' || :NEW.target_year
                   || ' (' || :NEW.method || '), below the limit of ' || v_limit || '.', 1, 400));
  END IF;
END;
/

/* =====================================================================
   DAILY JOBS (rules 7 and 8)
   ===================================================================== */
BEGIN
  DBMS_SCHEDULER.DROP_JOB('KL_DAILY_ESCALATE', force => TRUE);
EXCEPTION WHEN OTHERS THEN NULL;     -- job did not exist yet
END;
/
BEGIN
  DBMS_SCHEDULER.DROP_JOB('KL_DAILY_SERVICES', force => TRUE);
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'KL_DAILY_ESCALATE',
    job_type        => 'STORED_PROCEDURE',
    job_action      => 'KL_APP.ESCALATE_OVERDUE_REPORTS',
    start_date      => SYSTIMESTAMP,
    repeat_interval => 'FREQ=DAILY;BYHOUR=6;BYMINUTE=0',
    enabled         => TRUE,
    comments        => 'Rule 8: escalate citizen reports not resolved within 14 days');
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'KL_DAILY_SERVICES',
    job_type        => 'STORED_PROCEDURE',
    job_action      => 'KL_APP.FLAG_EXPIRED_SERVICES',
    start_date      => SYSTIMESTAMP,
    repeat_interval => 'FREQ=DAILY;BYHOUR=6;BYMINUTE=15',
    enabled         => TRUE,
    comments        => 'Rule 7: alert on services not confirmed for 90 days');
END;
/

-- List what was created
SELECT trigger_name, table_name, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;
