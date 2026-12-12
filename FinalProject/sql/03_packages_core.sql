-- ============================================================================
-- FILE: 03_packages_core.sql   (save as sql/03_packages_core.sql)
-- Covers Demo Step 6 (Business Rules), Step 7 (PL/SQL Security) and
-- Step 14 (Live Rule Edit).
-- Run after 01_create_tables.sql and 02_etl_loader.sql.
--
-- BUSINESS RULES
--   R1  Appointment date cannot be in the past
--   R2  Cannot book more than MAX_LEAD_DAYS ahead
--   R3  No second SCHEDULED appointment for the same patient, department, day
--   R4  Patient with RESTRICTED status or >= MAX_NOSHOWS no-shows is blocked
--       until an admin override
--   R5  Cancelling less than LATE_CANCEL_DAYS before the visit date is a
--       LATE_CANCEL (calendar days, because appointments have no time slot)
--   R6  Department daily capacity cannot be exceeded
--   R7  Inactive users, or roles without the permission, cannot act
--   R8  Patients can only act on their own records; doctors only on their own
--       appointments
--   R9  A visit can only be marked NO_SHOW / COMPLETED on or after its date
--   R10 Only ACTIVE doctors and departments can take bookings
--
-- ERROR CODES
--   -20001..-20004 security         -20010..-20026 appointment rules
--   -20090..-20092 rule configuration
-- ============================================================================

-- ############################################################################
-- 0. BUSINESS_RULES TABLE (change a rule live with one UPDATE / set_rule call)
-- ############################################################################
CREATE TABLE business_rules (
    rule_code   VARCHAR2(30) NOT NULL,
    rule_value  NUMBER NOT NULL,
    description VARCHAR2(200),
    updated_by  NUMBER,
    updated_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_business_rules PRIMARY KEY (rule_code),
    CONSTRAINT fk_rules_user FOREIGN KEY (updated_by) REFERENCES users(user_id),
    CONSTRAINT chk_rule_value CHECK (rule_value >= 0)
);
CREATE INDEX ix_rules_user ON business_rules (updated_by);

INSERT INTO business_rules (rule_code, rule_value, description)
VALUES ('MAX_NOSHOWS', 3, 'R4: no-shows after which a patient is blocked from booking');
INSERT INTO business_rules (rule_code, rule_value, description)
VALUES ('MAX_LEAD_DAYS', 90, 'R2: maximum days in advance an appointment can be booked');
INSERT INTO business_rules (rule_code, rule_value, description)
VALUES ('LATE_CANCEL_DAYS', 1, 'R5: cancelling fewer than this many calendar days before the visit is a late cancel');
INSERT INTO business_rules (rule_code, rule_value, description)
VALUES ('ALERT_RISK_PCT', 40, 'Trigger threshold: raise HIGH_RISK_NOSHOW alert above this predicted risk (%)');

-- Permission needed to edit rules (admin only)
INSERT INTO permissions (role_id, action_code, description)
SELECT role_id, 'EDIT_RULE', 'Change a business rule value' FROM roles WHERE role_name = 'ADMIN';

COMMIT;

-- ############################################################################
-- 1. PKG_SECURITY  (R7, R8)
-- ############################################################################
CREATE OR REPLACE PACKAGE pkg_security AS
    g_current_user_id   NUMBER;
    g_current_role      VARCHAR2(30);
    g_current_user_name VARCHAR2(100) := 'SYSTEM_ETL';

    -- Must be called first by every action. Sets the g_current_* values.
    PROCEDURE check_access(p_user_id IN NUMBER, p_action_code IN VARCHAR2);

    -- R8: if the current user is a PATIENT, the patient record must be theirs.
    PROCEDURE check_patient_scope(p_patient_id IN NUMBER);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

    PROCEDURE check_access(p_user_id IN NUMBER, p_action_code IN VARCHAR2) IS
        v_status    users.status%TYPE;
        v_full_name users.full_name%TYPE;
        v_role_id   users.role_id%TYPE;
        v_role_name roles.role_name%TYPE;
        v_has_perm  NUMBER;
    BEGIN
        -- Forget any previous caller so a failed check never leaves stale access.
        g_current_user_id := NULL;
        g_current_role    := NULL;

        SELECT u.status, u.full_name, u.role_id, r.role_name
        INTO v_status, v_full_name, v_role_id, v_role_name
        FROM users u JOIN roles r ON u.role_id = r.role_id
        WHERE u.user_id = p_user_id;

        IF v_status != 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20001,
                'ACCESS DENIED [Rule R7]: User "' || v_full_name || '" (ID ' || p_user_id || ') is INACTIVE.');
        END IF;

        SELECT COUNT(*) INTO v_has_perm
        FROM permissions WHERE role_id = v_role_id AND action_code = p_action_code;

        IF v_has_perm = 0 THEN
            RAISE_APPLICATION_ERROR(-20002,
                'PERMISSION DENIED [Rule R7]: Role "' || v_role_name || '" cannot perform "' || p_action_code || '".');
        END IF;

        g_current_user_id   := p_user_id;
        g_current_role      := v_role_name;
        g_current_user_name := v_role_name || ' ' || v_full_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20003, 'ACCESS DENIED: User ID ' || p_user_id || ' not found.');
    END check_access;

    PROCEDURE check_patient_scope(p_patient_id IN NUMBER) IS
        v_owner patients.user_id%TYPE;
    BEGIN
        IF g_current_role = 'PATIENT' THEN
            BEGIN
                SELECT user_id INTO v_owner FROM patients WHERE patient_id = p_patient_id;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    RAISE_APPLICATION_ERROR(-20020, 'NOT FOUND: Patient ID ' || p_patient_id || ' does not exist.');
            END;

            IF v_owner IS NULL OR v_owner <> g_current_user_id THEN
                RAISE_APPLICATION_ERROR(-20004,
                    'ACCESS DENIED [Rule R8]: Patients can only act on their own records.');
            END IF;
        END IF;
    END check_patient_scope;

END pkg_security;
/

-- ############################################################################
-- 2. PKG_RULES  (values come from BUSINESS_RULES, so they can be edited live)
-- ############################################################################
CREATE OR REPLACE PACKAGE pkg_rules AS
    FUNCTION get_value(p_rule_code IN VARCHAR2) RETURN NUMBER;
    FUNCTION max_noshows      RETURN NUMBER;   -- R4
    FUNCTION max_lead_days    RETURN NUMBER;   -- R2
    FUNCTION late_cancel_days RETURN NUMBER;   -- R5
    FUNCTION alert_risk_pct   RETURN NUMBER;   -- alert trigger threshold

    -- Demo Step 14: admin changes a rule; the change is logged in AUDIT_LOGS.
    PROCEDURE set_rule(p_actor_user_id IN NUMBER, p_rule_code IN VARCHAR2, p_new_value IN NUMBER);
END pkg_rules;
/

CREATE OR REPLACE PACKAGE BODY pkg_rules AS

    FUNCTION get_value(p_rule_code IN VARCHAR2) RETURN NUMBER IS
        v_val business_rules.rule_value%TYPE;
    BEGIN
        SELECT rule_value INTO v_val FROM business_rules WHERE rule_code = p_rule_code;
        RETURN v_val;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20090, 'CONFIG ERROR: Unknown business rule "' || p_rule_code || '".');
    END get_value;

    FUNCTION max_noshows      RETURN NUMBER IS BEGIN RETURN get_value('MAX_NOSHOWS');      END;
    FUNCTION max_lead_days    RETURN NUMBER IS BEGIN RETURN get_value('MAX_LEAD_DAYS');    END;
    FUNCTION late_cancel_days RETURN NUMBER IS BEGIN RETURN get_value('LATE_CANCEL_DAYS'); END;
    FUNCTION alert_risk_pct   RETURN NUMBER IS BEGIN RETURN get_value('ALERT_RISK_PCT');   END;

    PROCEDURE set_rule(p_actor_user_id IN NUMBER, p_rule_code IN VARCHAR2, p_new_value IN NUMBER) IS
        v_code business_rules.rule_code%TYPE := UPPER(TRIM(p_rule_code));
        v_old  NUMBER;
    BEGIN
        pkg_security.check_access(p_actor_user_id, 'EDIT_RULE');

        IF p_new_value IS NULL OR p_new_value < 0 THEN
            RAISE_APPLICATION_ERROR(-20092, 'RULE CHANGE BLOCKED: value must be a number >= 0.');
        END IF;

        v_old := get_value(v_code);   -- raises -20090 if the rule does not exist

        UPDATE business_rules
        SET rule_value = p_new_value, updated_by = p_actor_user_id, updated_at = SYSTIMESTAMP
        WHERE rule_code = v_code;

        -- BUSINESS_RULES has a text key, so record_id is 0 and the rule code goes in column_name.
        INSERT INTO audit_logs (table_name, record_id, action_type, column_name, old_value, new_value, changed_by)
        VALUES ('BUSINESS_RULES', 0, 'UPDATE', v_code, TO_CHAR(v_old), TO_CHAR(p_new_value), pkg_security.g_current_user_name);

        COMMIT;
    END set_rule;

END pkg_rules;
/

-- ############################################################################
-- 3. PKG_APPOINTMENTS
-- NOTE: p_department_id was removed from book_appointment. The department is
-- read from the doctor, so the two can never disagree.
-- ############################################################################
CREATE OR REPLACE PACKAGE pkg_appointments AS
    PROCEDURE book_appointment(
        p_actor_user_id    IN  NUMBER,
        p_patient_id       IN  NUMBER,
        p_doctor_id        IN  NUMBER,
        p_appointment_date IN  DATE,
        p_new_appt_id      OUT NUMBER,
        p_sms_received     IN  NUMBER DEFAULT 1
    );
    PROCEDURE cancel_appointment(p_actor_user_id IN NUMBER, p_appointment_id IN NUMBER);
    PROCEDURE mark_noshow(p_actor_user_id IN NUMBER, p_appointment_id IN NUMBER);
    PROCEDURE complete_appointment(p_actor_user_id IN NUMBER, p_appointment_id IN NUMBER);
    PROCEDURE override_patient_restriction(
        p_actor_user_id IN NUMBER,
        p_patient_id    IN NUMBER,
        p_reason        IN VARCHAR2
    );
END pkg_appointments;
/

CREATE OR REPLACE PACKAGE BODY pkg_appointments AS

    -- Private: fetch and lock one appointment, with a clear error if missing.
    PROCEDURE get_appt(
        p_appointment_id  IN  NUMBER,
        p_patient_id      OUT NUMBER,
        p_appt_date       OUT DATE,
        p_status          OUT VARCHAR2,
        p_doctor_user_id  OUT NUMBER
    ) IS
    BEGIN
        SELECT a.patient_id, a.appointment_date, a.status, d.user_id
        INTO p_patient_id, p_appt_date, p_status, p_doctor_user_id
        FROM appointments a JOIN doctors d ON d.doctor_id = a.doctor_id
        WHERE a.appointment_id = p_appointment_id
        FOR UPDATE OF a.status;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20016, 'NOT FOUND: Appointment ID ' || p_appointment_id || ' does not exist.');
    END get_appt;

    ----------------------------------------------------------------------------
    PROCEDURE book_appointment(
        p_actor_user_id    IN  NUMBER,
        p_patient_id       IN  NUMBER,
        p_doctor_id        IN  NUMBER,
        p_appointment_date IN  DATE,
        p_new_appt_id      OUT NUMBER,
        p_sms_received     IN  NUMBER DEFAULT 1
    ) IS
        v_restrict_status patients.restriction_status%TYPE;
        v_noshow_count    patients.no_show_count%TYPE;
        v_dept_id         doctors.department_id%TYPE;
        v_doc_status      doctors.status%TYPE;
        v_dept_status     departments.status%TYPE;
        v_capacity        departments.daily_capacity%TYPE;
        v_duplicate_cnt   NUMBER;
        v_daily_booked    NUMBER;
        v_lead_days       NUMBER;
        v_max_noshows     NUMBER;
    BEGIN
        pkg_security.check_access(p_actor_user_id, 'BOOK_APPOINTMENT');
        pkg_security.check_patient_scope(p_patient_id);

        IF p_appointment_date IS NULL THEN
            RAISE_APPLICATION_ERROR(-20017, 'BOOKING BLOCKED: Appointment date is required.');
        END IF;
        IF p_sms_received IS NULL OR p_sms_received NOT IN (0, 1) THEN
            RAISE_APPLICATION_ERROR(-20022, 'BOOKING BLOCKED: sms_received must be 0 or 1.');
        END IF;

        -- R1
        IF TRUNC(p_appointment_date) < TRUNC(SYSDATE) THEN
            RAISE_APPLICATION_ERROR(-20010, 'BOOKING BLOCKED [Rule R1]: Appointment date cannot be in the past.');
        END IF;

        -- R2
        v_lead_days := TRUNC(p_appointment_date) - TRUNC(SYSDATE);
        IF v_lead_days > pkg_rules.max_lead_days THEN
            RAISE_APPLICATION_ERROR(-20011,
                'BOOKING BLOCKED [Rule R2]: Cannot book more than ' || pkg_rules.max_lead_days || ' days ahead.');
        END IF;

        -- R4
        BEGIN
            SELECT restriction_status, no_show_count INTO v_restrict_status, v_noshow_count
            FROM patients WHERE patient_id = p_patient_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20020, 'NOT FOUND: Patient ID ' || p_patient_id || ' does not exist.');
        END;

        v_max_noshows := pkg_rules.max_noshows;
        IF v_restrict_status = 'RESTRICTED' OR v_noshow_count >= v_max_noshows THEN
            RAISE_APPLICATION_ERROR(-20012,
                'BOOKING BLOCKED [Rule R4]: Patient has ' || v_noshow_count || ' no-shows (limit: '
                || v_max_noshows || '). Admin override required.');
        END IF;

        -- R10 + lock the department row so two bookings cannot both pass the capacity check
        BEGIN
            SELECT d.department_id, d.status, dep.status, dep.daily_capacity
            INTO v_dept_id, v_doc_status, v_dept_status, v_capacity
            FROM doctors d JOIN departments dep ON dep.department_id = d.department_id
            WHERE d.doctor_id = p_doctor_id
            FOR UPDATE OF dep.daily_capacity;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20023, 'NOT FOUND: Doctor ID ' || p_doctor_id || ' does not exist.');
        END;

        IF v_doc_status != 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20018, 'BOOKING BLOCKED [Rule R10]: Doctor is not ACTIVE.');
        END IF;
        IF v_dept_status != 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20019, 'BOOKING BLOCKED [Rule R10]: Department is not ACTIVE.');
        END IF;

        -- R3
        SELECT COUNT(*) INTO v_duplicate_cnt
        FROM appointments
        WHERE patient_id = p_patient_id AND department_id = v_dept_id
          AND TRUNC(appointment_date) = TRUNC(p_appointment_date) AND status = 'SCHEDULED';

        IF v_duplicate_cnt > 0 THEN
            RAISE_APPLICATION_ERROR(-20013,
                'BOOKING BLOCKED [Rule R3]: Duplicate appointment on the same day in this department.');
        END IF;

        -- R6 (visits already completed or missed that day still used a slot)
        SELECT COUNT(*) INTO v_daily_booked
        FROM appointments
        WHERE department_id = v_dept_id AND TRUNC(appointment_date) = TRUNC(p_appointment_date)
          AND status IN ('SCHEDULED', 'COMPLETED', 'NO_SHOW');

        IF v_daily_booked >= v_capacity THEN
            RAISE_APPLICATION_ERROR(-20014,
                'BOOKING BLOCKED [Rule R6]: Department daily capacity (' || v_capacity || ') reached.');
        END IF;

        INSERT INTO appointments (
            patient_id, doctor_id, department_id, scheduled_date,
            appointment_date, lead_time_days, sms_received, status, created_by
        ) VALUES (
            p_patient_id, p_doctor_id, v_dept_id, SYSDATE,
            p_appointment_date, v_lead_days, p_sms_received, 'SCHEDULED', p_actor_user_id
        ) RETURNING appointment_id INTO p_new_appt_id;

        COMMIT;
    END book_appointment;

    ----------------------------------------------------------------------------
    PROCEDURE cancel_appointment(p_actor_user_id IN NUMBER, p_appointment_id IN NUMBER) IS
        v_patient_id  NUMBER;
        v_appt_date   DATE;
        v_status      appointments.status%TYPE;
        v_doc_user_id NUMBER;
        v_days_ahead  NUMBER;
        v_new_status  appointments.status%TYPE;
    BEGIN
        pkg_security.check_access(p_actor_user_id, 'CANCEL_APPOINTMENT');
        get_appt(p_appointment_id, v_patient_id, v_appt_date, v_status, v_doc_user_id);
        pkg_security.check_patient_scope(v_patient_id);

        IF v_status != 'SCHEDULED' THEN
            RAISE_APPLICATION_ERROR(-20015, 'ACTION BLOCKED: Only SCHEDULED appointments can be cancelled.');
        END IF;

        v_days_ahead := TRUNC(v_appt_date) - TRUNC(SYSDATE);
        IF v_days_ahead < 0 THEN
            RAISE_APPLICATION_ERROR(-20021,
                'ACTION BLOCKED: The visit date has passed. Mark it as NO_SHOW or COMPLETED instead.');
        END IF;

        -- R5
        v_new_status := CASE WHEN v_days_ahead < pkg_rules.late_cancel_days THEN 'LATE_CANCEL' ELSE 'CANCELLED' END;

        UPDATE appointments
        SET status = v_new_status, cancelled_at = SYSTIMESTAMP
        WHERE appointment_id = p_appointment_id;

        COMMIT;
    END cancel_appointment;

    ----------------------------------------------------------------------------
    PROCEDURE mark_noshow(p_actor_user_id IN NUMBER, p_appointment_id IN NUMBER) IS
        v_patient_id  NUMBER;
        v_appt_date   DATE;
        v_status      appointments.status%TYPE;
        v_doc_user_id NUMBER;
    BEGIN
        pkg_security.check_access(p_actor_user_id, 'MARK_NOSHOW');
        get_appt(p_appointment_id, v_patient_id, v_appt_date, v_status, v_doc_user_id);

        IF v_status != 'SCHEDULED' THEN
            RAISE_APPLICATION_ERROR(-20015, 'ACTION BLOCKED: Only SCHEDULED appointments can be marked as no-show.');
        END IF;

        -- R9
        IF TRUNC(v_appt_date) > TRUNC(SYSDATE) THEN
            RAISE_APPLICATION_ERROR(-20024,
                'ACTION BLOCKED [Rule R9]: Cannot mark a future appointment as no-show.');
        END IF;

        UPDATE appointments SET status = 'NO_SHOW' WHERE appointment_id = p_appointment_id;
        COMMIT;
    END mark_noshow;

    ----------------------------------------------------------------------------
    PROCEDURE complete_appointment(p_actor_user_id IN NUMBER, p_appointment_id IN NUMBER) IS
        v_patient_id  NUMBER;
        v_appt_date   DATE;
        v_status      appointments.status%TYPE;
        v_doc_user_id NUMBER;
    BEGIN
        pkg_security.check_access(p_actor_user_id, 'COMPLETE_APPOINTMENT');
        get_appt(p_appointment_id, v_patient_id, v_appt_date, v_status, v_doc_user_id);

        -- R8: a doctor can only complete their own appointments
        IF pkg_security.g_current_role = 'DOCTOR' AND v_doc_user_id <> pkg_security.g_current_user_id THEN
            RAISE_APPLICATION_ERROR(-20025,
                'ACCESS DENIED [Rule R8]: Doctors can only complete their own appointments.');
        END IF;

        IF v_status != 'SCHEDULED' THEN
            RAISE_APPLICATION_ERROR(-20015, 'ACTION BLOCKED: Only SCHEDULED appointments can be completed.');
        END IF;

        -- R9
        IF TRUNC(v_appt_date) > TRUNC(SYSDATE) THEN
            RAISE_APPLICATION_ERROR(-20024,
                'ACTION BLOCKED [Rule R9]: Cannot complete a future appointment.');
        END IF;

        UPDATE appointments SET status = 'COMPLETED' WHERE appointment_id = p_appointment_id;
        COMMIT;
    END complete_appointment;

    ----------------------------------------------------------------------------
    PROCEDURE override_patient_restriction(
        p_actor_user_id IN NUMBER,
        p_patient_id    IN NUMBER,
        p_reason        IN VARCHAR2
    ) IS
        v_old_count  patients.no_show_count%TYPE;
        v_old_status patients.restriction_status%TYPE;
    BEGIN
        pkg_security.check_access(p_actor_user_id, 'OVERRIDE_RESTRICTION');

        IF p_reason IS NULL OR LENGTH(TRIM(p_reason)) = 0 THEN
            RAISE_APPLICATION_ERROR(-20026, 'ACTION BLOCKED: A reason is required for an override.');
        END IF;

        BEGIN
            SELECT no_show_count, restriction_status INTO v_old_count, v_old_status
            FROM patients WHERE patient_id = p_patient_id FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20020, 'NOT FOUND: Patient ID ' || p_patient_id || ' does not exist.');
        END;

        UPDATE patients SET restriction_status = 'CLEAR', no_show_count = 0
        WHERE patient_id = p_patient_id;

        -- The reason is only known here, so this row is written explicitly.
        -- (The no-show history itself stays in APPOINTMENTS.)
        INSERT INTO audit_logs (table_name, record_id, action_type, column_name, old_value, new_value, changed_by)
        VALUES ('PATIENTS', p_patient_id, 'UPDATE', 'NO_SHOW_COUNT,RESTRICTION_STATUS',
                'count=' || v_old_count || ', status=' || v_old_status,
                'count=0, status=CLEAR. Reason: ' || SUBSTR(TRIM(p_reason), 1, 200),
                pkg_security.g_current_user_name);

        COMMIT;
    END override_patient_restriction;

END pkg_appointments;
/

-- ############################################################################
-- OPTIONAL HARDENING (run as the schema owner when you create an app user)
-- The rules above only protect you if people go through the packages:
--   GRANT EXECUTE ON pkg_appointments TO clinic_app;
--   GRANT EXECUTE ON pkg_rules        TO clinic_app;
--   -- and do NOT grant INSERT/UPDATE/DELETE on the tables themselves.
-- ############################################################################

-- ############################################################################
-- QUICK TEST (needs one patients row linked to the patient user, and a
-- demo patient with a patients.user_id). Expected result in the comments.
-- ############################################################################
/*
DECLARE
    v_admin   NUMBER; v_rec NUMBER; v_old NUMBER; v_doc NUMBER; v_pat_user NUMBER;
    v_doctor  NUMBER; v_patient NUMBER; v_appt NUMBER;
BEGIN
    SELECT user_id INTO v_admin    FROM users WHERE email = 'grace.admin@clinic.rw';
    SELECT user_id INTO v_rec      FROM users WHERE email = 'alice.rec@clinic.rw';
    SELECT user_id INTO v_old      FROM users WHERE email = 'eric.old@clinic.rw';
    SELECT user_id INTO v_pat_user FROM users WHERE email = 'clarisse@gmail.com';
    SELECT doctor_id INTO v_doctor FROM doctors WHERE license_number = 'RMC-2026-001';
    SELECT MIN(patient_id) INTO v_patient FROM patients;

    -- 1. Inactive user        -> ORA-20001
    BEGIN pkg_appointments.book_appointment(v_old, v_patient, v_doctor, TRUNC(SYSDATE) + 3, v_appt);
    EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;

    -- 2. Receptionist edits a rule -> ORA-20002
    BEGIN pkg_rules.set_rule(v_rec, 'MAX_NOSHOWS', 2);
    EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;

    -- 3. Past date            -> ORA-20010
    BEGIN pkg_appointments.book_appointment(v_rec, v_patient, v_doctor, TRUNC(SYSDATE) - 1, v_appt);
    EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;

    -- 4. Valid booking, then cancel next day (normal) / same day (late)
    pkg_appointments.book_appointment(v_rec, v_patient, v_doctor, TRUNC(SYSDATE) + 3, v_appt);
    pkg_appointments.cancel_appointment(v_rec, v_appt);

    -- 5. Live rule edit by admin (Demo Step 14)
    pkg_rules.set_rule(v_admin, 'MAX_NOSHOWS', 2);
END;
/
*/
