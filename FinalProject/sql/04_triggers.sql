-- ============================================================================
-- FILE: 04_triggers.sql   (save as sql/04_triggers.sql)
-- Aligned to 01_create_tables.sql and 03_packages_core.sql
-- Covers Demo Step 8 (4+ automatic actions) and Step 9 (audit history)
--
-- AUTOMATIC ACTIONS (brief item 5)
--   T1 trg_calc_lead_time          fills lead_time_days from the two dates
--   T2 trg_high_risk_alert         raises HIGH_RISK_NOSHOW from predictions
--   T3 trg_update_patient_noshow   counts no-shows, restricts the patient (R4),
--                                  raises LATE_CANCEL_PENALTY / CHRONIC_BLOCK
--   T4 trg_sync_dept_stats         keeps department_stats up to date
-- HISTORY (brief item 6)
--   T5 trg_audit_appointments, T6 trg_audit_users, T7 trg_audit_patients
--
-- NOTE ON LATE CANCELS: for the PATIENT penalty (R4) a late cancel counts like a
-- no-show. In department_stats it is counted as a cancellation, not a no-show,
-- so your no-show findings are not inflated.
--
-- HOW TO RUN THE 110k HISTORICAL LOAD (02_etl_loader.sql)
--   Before:  ALTER TRIGGER trg_high_risk_alert    DISABLE;
--            ALTER TRIGGER trg_sync_dept_stats    DISABLE;
--            ALTER TRIGGER trg_audit_appointments DISABLE;
--   Load:    EXEC pkg_etl.load_clean_data;
--   After:   ALTER TRIGGER trg_high_risk_alert    ENABLE;
--            ALTER TRIGGER trg_sync_dept_stats    ENABLE;
--            ALTER TRIGGER trg_audit_appointments ENABLE;
--            EXEC rebuild_department_stats;
--   (T3 only fires on UPDATE, so historical rows never change patients'
--    no_show_count. It starts at 0 and counts only live activity.)
-- ============================================================================

-- ############################################################################
-- T1: Auto-calculate lead_time_days
-- ############################################################################
CREATE OR REPLACE TRIGGER trg_calc_lead_time
BEFORE INSERT OR UPDATE OF scheduled_date, appointment_date ON appointments
FOR EACH ROW
BEGIN
    :NEW.lead_time_days := GREATEST(0, TRUNC(:NEW.appointment_date) - TRUNC(:NEW.scheduled_date));
END;
/

-- ############################################################################
-- T2: High-risk no-show alert from NOSHOW_PREDICTIONS
-- FIX: only for new SCHEDULED bookings (not historical rows), and only the
-- latest prediction week up to the appointment's week, instead of the highest
-- value ever stored.
-- ############################################################################
CREATE OR REPLACE TRIGGER trg_high_risk_alert
AFTER INSERT ON appointments
FOR EACH ROW
WHEN (NEW.status = 'SCHEDULED')
DECLARE
    v_bucket         VARCHAR2(20);
    v_neigh_id       NUMBER;
    v_predicted_rate NUMBER(5,2);
    v_threshold      NUMBER;
    v_appt_week      DATE := TRUNC(:NEW.appointment_date, 'IW');
BEGIN
    IF :NEW.lead_time_days = 0 THEN v_bucket := 'SAME_DAY';
    ELSIF :NEW.lead_time_days BETWEEN 1 AND 7 THEN v_bucket := '1_TO_7_DAYS';
    ELSIF :NEW.lead_time_days BETWEEN 8 AND 30 THEN v_bucket := '8_TO_30_DAYS';
    ELSE v_bucket := 'OVER_30_DAYS';
    END IF;

    SELECT neighborhood_id INTO v_neigh_id FROM patients WHERE patient_id = :NEW.patient_id;

    SELECT NVL(MAX(p.predicted_noshow_rate), 0)
    INTO v_predicted_rate
    FROM noshow_predictions p
    WHERE p.lead_time_bucket = v_bucket
      AND (p.neighborhood_id = v_neigh_id OR p.neighborhood_id IS NULL)
      AND p.predicted_for_week = (
            SELECT MAX(p2.predicted_for_week)
            FROM noshow_predictions p2
            WHERE p2.predicted_for_week <= v_appt_week
          );

    v_threshold := pkg_rules.alert_risk_pct;

    IF v_predicted_rate > v_threshold THEN
        INSERT INTO appointment_alerts (
            appointment_id, patient_id, alert_type, risk_score, message
        ) VALUES (
            :NEW.appointment_id, :NEW.patient_id, 'HIGH_RISK_NOSHOW', v_predicted_rate,
            'Predicted no-show rate (' || v_predicted_rate || '%) exceeds ' || v_threshold || '% threshold.'
        );
    END IF;
END;
/

-- ############################################################################
-- T3: Count no-shows and restrict the patient (R4)
-- FIX: the patient is set to RESTRICTED, and the CHRONIC_BLOCK alert is raised,
-- only when the status actually changes (no repeated alerts for every further
-- no-show).
-- ############################################################################
CREATE OR REPLACE TRIGGER trg_update_patient_noshow
AFTER UPDATE OF status ON appointments
FOR EACH ROW
WHEN (NEW.status IN ('NO_SHOW', 'LATE_CANCEL') AND OLD.status = 'SCHEDULED')
DECLARE
    v_new_count   NUMBER;
    v_max_noshows NUMBER;
BEGIN
    UPDATE patients
    SET no_show_count = no_show_count + 1
    WHERE patient_id = :NEW.patient_id
    RETURNING no_show_count INTO v_new_count;

    IF :NEW.status = 'LATE_CANCEL' THEN
        INSERT INTO appointment_alerts (appointment_id, patient_id, alert_type, message)
        VALUES (:NEW.appointment_id, :NEW.patient_id, 'LATE_CANCEL_PENALTY',
                'Cancelled fewer than ' || pkg_rules.late_cancel_days || ' day(s) ahead [Rule R5]. No-shows: ' || v_new_count);
    END IF;

    v_max_noshows := pkg_rules.max_noshows;
    IF v_new_count >= v_max_noshows THEN
        UPDATE patients SET restriction_status = 'RESTRICTED'
        WHERE patient_id = :NEW.patient_id AND restriction_status = 'CLEAR';

        IF SQL%ROWCOUNT > 0 THEN
            INSERT INTO appointment_alerts (appointment_id, patient_id, alert_type, message)
            VALUES (:NEW.appointment_id, :NEW.patient_id, 'CHRONIC_BLOCK',
                    'Reached ' || v_new_count || ' no-shows [Rule R4 limit: ' || v_max_noshows || ']. Status set to RESTRICTED.');
        END IF;
    END IF;
END;
/

-- ############################################################################
-- T4: Keep department_stats in sync
-- FIXES: an appointment inserted with a final status (COMPLETED / NO_SHOW) is
-- now counted in the right column; LATE_CANCEL goes to total_cancelled; and two
-- sessions creating the same (department, day) row at once no longer fail with
-- ORA-00001.
-- ############################################################################
CREATE OR REPLACE TRIGGER trg_sync_dept_stats
AFTER INSERT OR UPDATE OF status ON appointments
FOR EACH ROW
DECLARE
    v_stat_date DATE := TRUNC(:NEW.appointment_date);
    v_booked    NUMBER := 0;
    v_completed NUMBER := 0;
    v_noshows   NUMBER := 0;
    v_cancelled NUMBER := 0;
BEGIN
    IF INSERTING THEN
        v_booked := 1;
    ELSIF :OLD.status <> 'SCHEDULED' THEN
        RETURN;   -- only SCHEDULED visits move to a final status
    END IF;

    IF :NEW.status = 'COMPLETED' THEN
        v_completed := 1;
    ELSIF :NEW.status = 'NO_SHOW' THEN
        v_noshows := 1;
    ELSIF :NEW.status IN ('CANCELLED', 'LATE_CANCEL') THEN
        v_cancelled := 1;
    END IF;

    IF v_booked + v_completed + v_noshows + v_cancelled = 0 THEN
        RETURN;   -- nothing to count
    END IF;

    UPDATE department_stats
    SET total_booked    = total_booked    + v_booked,
        total_completed = total_completed + v_completed,
        total_noshows   = total_noshows   + v_noshows,
        total_cancelled = total_cancelled + v_cancelled
    WHERE department_id = :NEW.department_id AND stat_date = v_stat_date;

    IF SQL%ROWCOUNT = 0 THEN
        BEGIN
            INSERT INTO department_stats (department_id, stat_date, total_booked, total_completed, total_noshows, total_cancelled)
            VALUES (:NEW.department_id, v_stat_date, v_booked, v_completed, v_noshows, v_cancelled);
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN   -- another session just created the row
                UPDATE department_stats
                SET total_booked    = total_booked    + v_booked,
                    total_completed = total_completed + v_completed,
                    total_noshows   = total_noshows   + v_noshows,
                    total_cancelled = total_cancelled + v_cancelled
                WHERE department_id = :NEW.department_id AND stat_date = v_stat_date;
        END;
    END IF;
END;
/

-- Rebuilds department_stats from APPOINTMENTS. Run it after the historical load
-- (triggers disabled) or whenever the numbers need to be recalculated.
-- Maintenance task for the schema owner, not a user action.
CREATE OR REPLACE PROCEDURE rebuild_department_stats IS
BEGIN
    DELETE FROM department_stats;

    INSERT INTO department_stats (department_id, stat_date, total_booked, total_completed, total_noshows, total_cancelled)
    SELECT department_id,
           TRUNC(appointment_date),
           COUNT(*),
           COUNT(CASE WHEN status = 'COMPLETED' THEN 1 END),
           COUNT(CASE WHEN status = 'NO_SHOW' THEN 1 END),
           COUNT(CASE WHEN status IN ('CANCELLED', 'LATE_CANCEL') THEN 1 END)
    FROM appointments
    GROUP BY department_id, TRUNC(appointment_date);

    COMMIT;
END rebuild_department_stats;
/

-- ############################################################################
-- T5: Audit log on appointments
-- NOTE: "who" is the last user that passed pkg_security.check_access in the
-- session. That is correct for calls through the packages; direct UPDATEs in
-- SQL Developer would be attributed to that last user, which is why the
-- packages should be the only way in (see the hardening note in 03).
-- ############################################################################
CREATE OR REPLACE TRIGGER trg_audit_appointments
AFTER INSERT OR UPDATE OF status ON appointments
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO audit_logs (table_name, record_id, action_type, column_name, old_value, new_value, changed_by)
        VALUES ('APPOINTMENTS', :NEW.appointment_id, 'INSERT', 'STATUS', NULL, :NEW.status, pkg_security.g_current_user_name);
    ELSIF :OLD.status <> :NEW.status THEN
        INSERT INTO audit_logs (table_name, record_id, action_type, column_name, old_value, new_value, changed_by)
        VALUES ('APPOINTMENTS', :NEW.appointment_id, 'UPDATE', 'STATUS', :OLD.status, :NEW.status, pkg_security.g_current_user_name);
    END IF;
END;
/

-- ############################################################################
-- T6: Audit log on user account changes
-- FIX: status and role changes are logged separately and only when the value
-- really changed (before, a role change was logged as a STATUS change).
-- ############################################################################
CREATE OR REPLACE TRIGGER trg_audit_users
AFTER UPDATE OF status, role_id ON users
FOR EACH ROW
BEGIN
    IF :OLD.status <> :NEW.status THEN
        INSERT INTO audit_logs (table_name, record_id, action_type, column_name, old_value, new_value, changed_by)
        VALUES ('USERS', :NEW.user_id, 'UPDATE', 'STATUS', :OLD.status, :NEW.status, pkg_security.g_current_user_name);
    END IF;

    IF :OLD.role_id <> :NEW.role_id THEN
        INSERT INTO audit_logs (table_name, record_id, action_type, column_name, old_value, new_value, changed_by)
        VALUES ('USERS', :NEW.user_id, 'UPDATE', 'ROLE_ID', TO_CHAR(:OLD.role_id), TO_CHAR(:NEW.role_id), pkg_security.g_current_user_name);
    END IF;
END;
/

-- ############################################################################
-- T7 (new): Audit log on patient restriction decisions
-- Records every RESTRICTED / CLEAR decision, whether made by T3 or by an admin
-- override. The override also writes its own row, which carries the reason.
-- ############################################################################
CREATE OR REPLACE TRIGGER trg_audit_patients
AFTER UPDATE OF restriction_status ON patients
FOR EACH ROW
WHEN (OLD.restriction_status <> NEW.restriction_status)
BEGIN
    INSERT INTO audit_logs (table_name, record_id, action_type, column_name, old_value, new_value, changed_by)
    VALUES ('PATIENTS', :NEW.patient_id, 'UPDATE', 'RESTRICTION_STATUS', :OLD.restriction_status, :NEW.restriction_status, pkg_security.g_current_user_name);
END;
/

-- ############################################################################
-- QUICK TEST (after loading a patient, see the test block in 03)
--   1. Book 3 appointments for one patient on different days.
--   2. Use pkg_appointments.mark_noshow on each (visit dates must be today or
--      earlier, so insert the test rows with past dates directly, with triggers on).
--   3. After the 3rd:  SELECT restriction_status FROM patients WHERE patient_id = :id;  -> RESTRICTED
--      SELECT alert_type, message FROM appointment_alerts WHERE patient_id = :id;       -> CHRONIC_BLOCK
--      SELECT * FROM audit_logs ORDER BY audit_id DESC;
--   4. Demo Step 14:  pkg_rules.set_rule(<admin_id>, 'MAX_NOSHOWS', 2);
-- ############################################################################
