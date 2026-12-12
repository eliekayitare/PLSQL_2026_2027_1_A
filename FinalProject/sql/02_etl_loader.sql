-- ============================================================================
-- FILE: 02_etl_loader.sql   (save as sql/02_etl_loader.sql)
-- Aligned to 01_create_tables.sql, 03_packages_core.sql and 04_triggers.sql
-- Covers Demo Step 5: Staging -> BULK COLLECT (1000) + FORALL -> LOAD_LOG & REJECTED_ROWS
--
-- RUN ORDER
--   1. 00_drop_tables.sql (only for a clean restart)
--   2. 01_create_tables.sql
--   3. 02_etl_loader.sql      (this file: seeds, package, report view)
--   4. 03_packages_core.sql
--   5. 04_triggers.sql
--   6. Load the CSV into STG_APPOINTMENTS_RAW (import wizard or external table),
--      check it:  SELECT COUNT(*) FROM stg_appointments_raw;
--   7. SET SERVEROUTPUT ON
--      EXEC pkg_etl.load_clean_data;
--      EXEC pkg_etl.print_report;
--      EXEC pkg_etl.seed_demo_patient;     -- after the load, see note below
--
-- DATA DECISIONS (explain these in your report)
--   * Rows with a bad age, bad dates, appointment before scheduling, bad gender,
--     bad flags, missing ids or duplicate AppointmentID are NOT loaded. They
--     are kept in REJECTED_ROWS with a code and reason.
--   * The same patient appears on many rows: the FIRST row seen decides the
--     patient's age and neighborhood. The number of later rows that disagree is
--     written to LOAD_LOG.NOTES.
--   * The Kaggle file has no doctor or department: every historical appointment
--     is assigned to one default doctor and department (General Outpatient).
--   * ScheduledDay keeps its time of day; AppointmentDay is a date only.
--   * pkg_etl.seed_demo_patient creates an invented demo patient (patient role
--     demos). It has no kaggle_patient_ref, so exclude it from findings with
--     WHERE kaggle_patient_ref IS NOT NULL.
-- ============================================================================

-- ############################################################################
-- 1. SEED PERMISSIONS, DEMO USERS, DEPARTMENT AND DOCTOR (safe to re-run)
-- ############################################################################
INSERT INTO permissions (role_id, action_code, description)
SELECT r.role_id, 'BOOK_APPOINTMENT', 'Book patient appointment' FROM roles r
WHERE r.role_name IN ('ADMIN', 'RECEPTIONIST', 'PATIENT')
  AND NOT EXISTS (SELECT 1 FROM permissions p WHERE p.role_id = r.role_id AND p.action_code = 'BOOK_APPOINTMENT');

INSERT INTO permissions (role_id, action_code, description)
SELECT r.role_id, 'CANCEL_APPOINTMENT', 'Cancel appointment' FROM roles r
WHERE r.role_name IN ('ADMIN', 'RECEPTIONIST', 'PATIENT')
  AND NOT EXISTS (SELECT 1 FROM permissions p WHERE p.role_id = r.role_id AND p.action_code = 'CANCEL_APPOINTMENT');

INSERT INTO permissions (role_id, action_code, description)
SELECT r.role_id, 'MARK_NOSHOW', 'Mark scheduled visit as no-show' FROM roles r
WHERE r.role_name IN ('ADMIN', 'RECEPTIONIST')
  AND NOT EXISTS (SELECT 1 FROM permissions p WHERE p.role_id = r.role_id AND p.action_code = 'MARK_NOSHOW');

INSERT INTO permissions (role_id, action_code, description)
SELECT r.role_id, 'COMPLETE_APPOINTMENT', 'Mark visit completed' FROM roles r
WHERE r.role_name IN ('ADMIN', 'DOCTOR')
  AND NOT EXISTS (SELECT 1 FROM permissions p WHERE p.role_id = r.role_id AND p.action_code = 'COMPLETE_APPOINTMENT');

INSERT INTO permissions (role_id, action_code, description)
SELECT r.role_id, 'OVERRIDE_RESTRICTION', 'Clear chronic no-show block' FROM roles r
WHERE r.role_name = 'ADMIN'
  AND NOT EXISTS (SELECT 1 FROM permissions p WHERE p.role_id = r.role_id AND p.action_code = 'OVERRIDE_RESTRICTION');

-- Demo users (System ETL is already seeded by 01_create_tables.sql)
INSERT INTO users (role_id, full_name, email, status)
SELECT r.role_id, 'Grace Uwase', 'grace.admin@clinic.rw', 'ACTIVE' FROM roles r
WHERE r.role_name = 'ADMIN' AND NOT EXISTS (SELECT 1 FROM users WHERE email = 'grace.admin@clinic.rw');

INSERT INTO users (role_id, full_name, email, status)
SELECT r.role_id, 'Alice Mukamana', 'alice.rec@clinic.rw', 'ACTIVE' FROM roles r
WHERE r.role_name = 'RECEPTIONIST' AND NOT EXISTS (SELECT 1 FROM users WHERE email = 'alice.rec@clinic.rw');

INSERT INTO users (role_id, full_name, email, status)
SELECT r.role_id, 'Dr. Jean Habimana', 'jean.doc@clinic.rw', 'ACTIVE' FROM roles r
WHERE r.role_name = 'DOCTOR' AND NOT EXISTS (SELECT 1 FROM users WHERE email = 'jean.doc@clinic.rw');

INSERT INTO users (role_id, full_name, email, status)
SELECT r.role_id, 'Eric Inactive', 'eric.old@clinic.rw', 'INACTIVE' FROM roles r
WHERE r.role_name = 'RECEPTIONIST' AND NOT EXISTS (SELECT 1 FROM users WHERE email = 'eric.old@clinic.rw');

INSERT INTO users (role_id, full_name, email, status)
SELECT r.role_id, 'Patient Clarisse', 'clarisse@gmail.com', 'ACTIVE' FROM roles r
WHERE r.role_name = 'PATIENT' AND NOT EXISTS (SELECT 1 FROM users WHERE email = 'clarisse@gmail.com');

-- Default department and doctor for the historical Kaggle appointments
INSERT INTO departments (department_name, daily_capacity, avg_consult_mins, status)
SELECT 'General Outpatient', 500, 20, 'ACTIVE' FROM dual
WHERE NOT EXISTS (SELECT 1 FROM departments WHERE department_name = 'General Outpatient');

INSERT INTO doctors (user_id, department_id, license_number, specialization, status)
SELECT u.user_id, d.department_id, 'RMC-2026-001', 'General Medicine', 'ACTIVE'
FROM users u CROSS JOIN departments d
WHERE u.email = 'jean.doc@clinic.rw' AND d.department_name = 'General Outpatient'
  AND NOT EXISTS (SELECT 1 FROM doctors WHERE license_number = 'RMC-2026-001');

COMMIT;

-- ############################################################################
-- 2. LOAD REPORT VIEW (what was rejected, by reason)
-- ############################################################################
CREATE OR REPLACE VIEW v_reject_summary AS
SELECT load_id,
       reject_code,
       COUNT(*)           AS rows_rejected,
       MIN(reject_reason) AS sample_reason
FROM rejected_rows
GROUP BY load_id, reject_code;

-- ############################################################################
-- 3. PKG_ETL
-- ############################################################################
CREATE OR REPLACE PACKAGE pkg_etl AS
    -- p_manage_triggers = 'Y': switches off the alert, stats and audit triggers
    -- during the load, switches them back on afterwards and rebuilds
    -- department_stats (only if 04_triggers.sql has been run).
    PROCEDURE load_clean_data(
        p_source_name     IN VARCHAR2 DEFAULT 'KaggleV2-May-2016.csv',
        p_manage_triggers IN VARCHAR2 DEFAULT 'Y'
    );
    -- Prints the loaded / rejected report (SET SERVEROUTPUT ON first).
    PROCEDURE print_report(p_load_id IN NUMBER DEFAULT NULL);
    -- Creates an invented demo patient linked to the demo patient user.
    PROCEDURE seed_demo_patient;
END pkg_etl;
/

CREATE OR REPLACE PACKAGE BODY pkg_etl AS

    c_batch_size CONSTANT PLS_INTEGER := 1000;

    CURSOR c_stg IS
        SELECT row_id, patient_id, appointment_id, gender,
               scheduled_day, appointment_day, age, neighbourhood,
               scholarship, hipertension, diabetes,
               alcoholism, handcap, sms_received, no_show
        FROM stg_appointments_raw
        ORDER BY row_id;

    TYPE t_stg_tab IS TABLE OF c_stg%ROWTYPE;

    -- One validated, converted row
    TYPE t_clean IS RECORD (
        pat_ref  VARCHAR2(30),
        appt_ref NUMBER,
        gender   CHAR(1),
        age      NUMBER,
        sched    DATE,
        appt     DATE,
        neigh    VARCHAR2(100),
        sch      NUMBER,
        hyp      NUMBER,
        dia      NUMBER,
        alc      NUMBER,
        hand     NUMBER,
        sms      NUMBER,
        status   VARCHAR2(20)
    );

    -- Accepted rows waiting for the FORALL insert
    TYPE t_appt_rec IS RECORD (
        stg_row_id       NUMBER,
        kaggle_appt_ref  NUMBER,
        patient_id       NUMBER,
        scheduled_date   DATE,
        appointment_date DATE,
        lead_time_days   NUMBER,
        sms_received     NUMBER,
        status           VARCHAR2(20)
    );
    TYPE t_appt_tab IS TABLE OF t_appt_rec INDEX BY PLS_INTEGER;
    TYPE t_rej_tab  IS TABLE OF rejected_rows%ROWTYPE INDEX BY PLS_INTEGER;

    -- Lookup caches (avoid one query per row)
    TYPE t_neigh_map IS TABLE OF NUMBER INDEX BY VARCHAR2(100);
    TYPE t_pat_rec   IS RECORD (id NUMBER, neigh NUMBER, age NUMBER);
    TYPE t_pat_map   IS TABLE OF t_pat_rec INDEX BY VARCHAR2(30);
    g_neigh t_neigh_map;
    g_pat   t_pat_map;

    ----------------------------------------------------------------------------
    -- Small helpers
    ----------------------------------------------------------------------------
    FUNCTION to_num(p IN VARCHAR2) RETURN NUMBER IS
    BEGIN
        RETURN TO_NUMBER(TRIM(p));
    EXCEPTION
        WHEN OTHERS THEN RETURN NULL;
    END to_num;

    -- Kaggle format: 2016-04-29T18:38:08Z (time kept when present)
    FUNCTION parse_dt(p IN VARCHAR2) RETURN DATE IS
        s VARCHAR2(50) := TRIM(p);
    BEGIN
        IF s IS NULL THEN
            RETURN NULL;
        ELSIF LENGTH(s) >= 19 THEN
            RETURN TO_DATE(SUBSTR(s, 1, 10) || ' ' || SUBSTR(s, 12, 8), 'YYYY-MM-DD HH24:MI:SS');
        ELSE
            RETURN TO_DATE(SUBSTR(s, 1, 10), 'YYYY-MM-DD');
        END IF;
    END parse_dt;

    FUNCTION raw_text(p IN c_stg%ROWTYPE) RETURN VARCHAR2 IS
    BEGIN
        RETURN SUBSTR('Pat=' || p.patient_id || ',Appt=' || p.appointment_id || ',Gender=' || p.gender
                   || ',Age=' || p.age || ',Sched=' || p.scheduled_day || ',ApptDay=' || p.appointment_day
                   || ',Neigh=' || p.neighbourhood || ',Sch=' || p.scholarship || ',Hyp=' || p.hipertension
                   || ',Dia=' || p.diabetes || ',Alc=' || p.alcoholism || ',Hand=' || p.handcap
                   || ',SMS=' || p.sms_received || ',NoShow=' || p.no_show, 1, 1000);
    END raw_text;

    PROCEDURE add_reject(
        p_tab        IN OUT NOCOPY t_rej_tab,
        p_load_id    IN NUMBER,
        p_stg_row_id IN NUMBER,
        p_source_ref IN VARCHAR2,
        p_code       IN VARCHAR2,
        p_reason     IN VARCHAR2,
        p_raw        IN VARCHAR2
    ) IS
        n PLS_INTEGER := p_tab.COUNT + 1;
    BEGIN
        p_tab(n).load_id       := p_load_id;
        p_tab(n).stg_row_id    := p_stg_row_id;
        p_tab(n).source_ref    := SUBSTR(p_source_ref, 1, 50);
        p_tab(n).reject_code   := SUBSTR(p_code, 1, 30);
        p_tab(n).reject_reason := SUBSTR(p_reason, 1, 300);
        p_tab(n).raw_data      := SUBSTR(p_raw, 1, 1000);
    END add_reject;

    PROCEDURE set_triggers(p_enable IN BOOLEAN) IS
    BEGIN
        FOR t IN (SELECT column_value AS tname
                  FROM TABLE(sys.odcivarchar2list('TRG_HIGH_RISK_ALERT', 'TRG_SYNC_DEPT_STATS', 'TRG_AUDIT_APPOINTMENTS')))
        LOOP
            BEGIN
                EXECUTE IMMEDIATE 'ALTER TRIGGER ' || t.tname || CASE WHEN p_enable THEN ' ENABLE' ELSE ' DISABLE' END;
            EXCEPTION
                WHEN OTHERS THEN
                    IF SQLCODE != -4080 THEN   -- ORA-04080: trigger does not exist (04 not run yet)
                        RAISE;
                    END IF;
            END;
        END LOOP;
    END set_triggers;

    ----------------------------------------------------------------------------
    -- Validation: every check returns a code and a reason instead of raising.
    ----------------------------------------------------------------------------
    PROCEDURE validate_row(
        p_row    IN  c_stg%ROWTYPE,
        p_clean  OUT t_clean,
        p_code   OUT VARCHAR2,
        p_reason OUT VARCHAR2
    ) IS
        v_ref VARCHAR2(100);
        v_n   NUMBER;
        v_txt VARCHAR2(100);
    BEGIN
        p_code := NULL;
        p_reason := NULL;

        -- Patient id: plain integer (a trailing .0 is removed)
        v_ref := REGEXP_REPLACE(TRIM(p_row.patient_id), '\.0+$', '');
        IF v_ref IS NULL OR NOT REGEXP_LIKE(v_ref, '^[0-9]{1,30}$') THEN
            p_code   := 'INVALID_PATIENT_ID';
            p_reason := 'Patient ID missing or not a plain integer (scientific notation?): ' || SUBSTR(p_row.patient_id, 1, 60);
            RETURN;
        END IF;
        p_clean.pat_ref := v_ref;

        -- Appointment id
        v_n := to_num(p_row.appointment_id);
        IF v_n IS NULL OR v_n <= 0 OR v_n <> TRUNC(v_n) OR v_n > 999999999999999 THEN
            p_code   := 'INVALID_APPT_ID';
            p_reason := 'AppointmentID missing or not a valid integer: ' || SUBSTR(p_row.appointment_id, 1, 60);
            RETURN;
        END IF;
        p_clean.appt_ref := v_n;

        -- Age 0..120 (catches Age = -1 and impossible ages)
        v_n := to_num(p_row.age);
        IF v_n IS NULL THEN
            p_code   := 'INVALID_AGE_FMT';
            p_reason := 'Missing or non-numeric age: ' || SUBSTR(p_row.age, 1, 60);
            RETURN;
        ELSIF v_n < 0 OR v_n > 120 THEN
            p_code   := 'INVALID_AGE';
            p_reason := 'Age out of valid range (0-120): ' || p_row.age;
            RETURN;
        END IF;
        p_clean.age := ROUND(v_n);

        -- Dates, and AppointmentDay must not be before ScheduledDay (by calendar day)
        BEGIN
            p_clean.sched := parse_dt(p_row.scheduled_day);
            p_clean.appt  := parse_dt(p_row.appointment_day);
        EXCEPTION
            WHEN OTHERS THEN
                p_code   := 'INVALID_DATE_FMT';
                p_reason := 'Unparseable date: Sched=' || SUBSTR(p_row.scheduled_day, 1, 40) || ', Appt=' || SUBSTR(p_row.appointment_day, 1, 40);
                RETURN;
        END;
        IF p_clean.sched IS NULL OR p_clean.appt IS NULL THEN
            p_code   := 'INVALID_DATE_FMT';
            p_reason := 'Missing scheduled or appointment date.';
            RETURN;
        END IF;
        IF TRUNC(p_clean.appt) < TRUNC(p_clean.sched) THEN
            p_code   := 'DATE_ORDER_ERR';
            p_reason := 'Appointment date (' || p_row.appointment_day || ') precedes scheduled date (' || p_row.scheduled_day || ')';
            RETURN;
        END IF;

        -- Gender
        v_txt := UPPER(TRIM(p_row.gender));
        IF v_txt IS NULL OR v_txt NOT IN ('M', 'F') THEN
            p_code   := 'INVALID_GENDER';
            p_reason := 'Gender must be M or F, got: ' || SUBSTR(p_row.gender, 1, 20);
            RETURN;
        END IF;
        p_clean.gender := v_txt;

        -- Flags: 0/1 (handicap 0..4)
        p_clean.sch := to_num(p_row.scholarship);
        p_clean.hyp := to_num(p_row.hipertension);
        p_clean.dia := to_num(p_row.diabetes);
        p_clean.alc := to_num(p_row.alcoholism);
        p_clean.sms := to_num(p_row.sms_received);
        p_clean.hand := to_num(p_row.handcap);

        IF p_clean.sch IS NULL OR p_clean.sch NOT IN (0, 1)
           OR p_clean.hyp IS NULL OR p_clean.hyp NOT IN (0, 1)
           OR p_clean.dia IS NULL OR p_clean.dia NOT IN (0, 1)
           OR p_clean.alc IS NULL OR p_clean.alc NOT IN (0, 1)
           OR p_clean.sms IS NULL OR p_clean.sms NOT IN (0, 1) THEN
            p_code   := 'INVALID_FLAG';
            p_reason := 'A 0/1 field (scholarship, hypertension, diabetes, alcoholism, SMS) is missing or invalid.';
            RETURN;
        END IF;
        IF p_clean.hand IS NULL OR p_clean.hand NOT BETWEEN 0 AND 4 OR p_clean.hand <> TRUNC(p_clean.hand) THEN
            p_code   := 'INVALID_HANDICAP';
            p_reason := 'Handicap must be an integer 0-4, got: ' || SUBSTR(p_row.handcap, 1, 20);
            RETURN;
        END IF;

        -- No-show label
        v_txt := UPPER(TRIM(p_row.no_show));
        IF v_txt = 'YES' THEN
            p_clean.status := 'NO_SHOW';
        ELSIF v_txt = 'NO' THEN
            p_clean.status := 'COMPLETED';
        ELSE
            p_code   := 'INVALID_NOSHOW';
            p_reason := 'No-show must be Yes or No, got: ' || SUBSTR(p_row.no_show, 1, 20);
            RETURN;
        END IF;

        -- Neighbourhood
        v_txt := UPPER(TRIM(p_row.neighbourhood));
        IF v_txt IS NULL THEN
            p_code   := 'MISSING_NEIGHBOURHOOD';
            p_reason := 'Neighbourhood is empty.';
            RETURN;
        ELSIF LENGTH(v_txt) > 100 THEN
            p_code   := 'INVALID_NEIGHBOURHOOD';
            p_reason := 'Neighbourhood name longer than 100 characters.';
            RETURN;
        END IF;
        p_clean.neigh := v_txt;
    END validate_row;

    ----------------------------------------------------------------------------
    -- Lookups that insert when the row is new (with caches)
    ----------------------------------------------------------------------------
    FUNCTION get_neigh_id(p_name IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        IF g_neigh.EXISTS(p_name) THEN
            RETURN g_neigh(p_name);
        END IF;

        BEGIN
            SELECT neighborhood_id INTO v_id FROM neighborhoods WHERE neighborhood_name = p_name;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                INSERT INTO neighborhoods (neighborhood_name) VALUES (p_name)
                RETURNING neighborhood_id INTO v_id;
        END;

        g_neigh(p_name) := v_id;
        RETURN v_id;
    END get_neigh_id;

    -- First row seen for a patient wins. p_conflicts counts later rows whose
    -- age or neighborhood differ from the stored patient.
    FUNCTION get_patient_id(
        p_clean     IN     t_clean,
        p_neigh_id  IN     NUMBER,
        p_conflicts IN OUT NUMBER
    ) RETURN NUMBER IS
        v_rec   t_pat_rec;
        v_found BOOLEAN := TRUE;
    BEGIN
        IF g_pat.EXISTS(p_clean.pat_ref) THEN
            v_rec := g_pat(p_clean.pat_ref);
        ELSE
            BEGIN
                SELECT patient_id, neighborhood_id, age INTO v_rec.id, v_rec.neigh, v_rec.age
                FROM patients WHERE kaggle_patient_ref = p_clean.pat_ref;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN v_found := FALSE;
            END;
        END IF;

        IF v_found THEN
            IF v_rec.neigh <> p_neigh_id OR v_rec.age <> p_clean.age THEN
                p_conflicts := p_conflicts + 1;
            END IF;
        ELSE
            INSERT INTO patients (
                neighborhood_id, kaggle_patient_ref, gender, age,
                scholarship, hypertension, diabetes, alcoholism, handicap
            ) VALUES (
                p_neigh_id, p_clean.pat_ref, p_clean.gender, p_clean.age,
                p_clean.sch, p_clean.hyp, p_clean.dia, p_clean.alc, p_clean.hand
            ) RETURNING patient_id INTO v_rec.id;
            v_rec.neigh := p_neigh_id;
            v_rec.age   := p_clean.age;
        END IF;

        g_pat(p_clean.pat_ref) := v_rec;
        RETURN v_rec.id;
    END get_patient_id;

    ----------------------------------------------------------------------------
    -- MAIN LOAD
    ----------------------------------------------------------------------------
    PROCEDURE load_clean_data(
        p_source_name     IN VARCHAR2 DEFAULT 'KaggleV2-May-2016.csv',
        p_manage_triggers IN VARCHAR2 DEFAULT 'Y'
    ) IS
        e_forall_errors EXCEPTION;
        PRAGMA EXCEPTION_INIT(e_forall_errors, -24381);

        v_batch   t_stg_tab;
        v_appts   t_appt_tab;
        v_rejects t_rej_tab;
        v_clean   t_clean;

        v_load_id      NUMBER;
        v_sys_user_id  NUMBER;
        v_def_doc_id   NUMBER;
        v_def_dept_id  NUMBER;

        v_total_read     NUMBER := 0;
        v_total_loaded   NUMBER := 0;
        v_total_rejected NUMBER := 0;
        v_conflicts      NUMBER := 0;

        v_code     VARCHAR2(30);
        v_reason   VARCHAR2(300);
        v_neigh_id NUMBER;
        v_pat_id   NUMBER;
        v_idx      PLS_INTEGER;
        v_bulk_errs PLS_INTEGER;
        v_err_idx   PLS_INTEGER;
        v_err_code  NUMBER;
        v_err       VARCHAR2(300);
        v_triggers_off BOOLEAN := FALSE;
        v_cnt       NUMBER;
    BEGIN
        -- Required seed data (clear message instead of a raw NO_DATA_FOUND)
        BEGIN
            SELECT user_id INTO v_sys_user_id FROM users WHERE email = 'system.etl@clinic.local';
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20100, 'ETL BLOCKED: System ETL user not found. Run 01_create_tables.sql first.');
        END;
        BEGIN
            SELECT doctor_id, department_id INTO v_def_doc_id, v_def_dept_id
            FROM doctors WHERE license_number = 'RMC-2026-001';
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20101, 'ETL BLOCKED: Default doctor RMC-2026-001 not found. Run the seed section of 02_etl_loader.sql.');
        END;

        -- Alert / stats / audit triggers off during the bulk load (DDL commits)
        IF p_manage_triggers = 'Y' THEN
            set_triggers(FALSE);
            v_triggers_off := TRUE;
        END IF;

        g_neigh.DELETE;
        g_pat.DELETE;

        INSERT INTO load_log (source_name, run_by, notes)
        VALUES (p_source_name, USER, 'Batch ETL load (BULK COLLECT LIMIT ' || c_batch_size || ' + FORALL SAVE EXCEPTIONS)')
        RETURNING load_id INTO v_load_id;
        COMMIT;

        OPEN c_stg;
        LOOP
            FETCH c_stg BULK COLLECT INTO v_batch LIMIT c_batch_size;
            EXIT WHEN v_batch.COUNT = 0;

            v_appts.DELETE;
            v_rejects.DELETE;
            v_total_read := v_total_read + v_batch.COUNT;

            -- 1. Validate every row; resolve neighborhood and patient for good rows
            FOR i IN 1 .. v_batch.COUNT LOOP
                validate_row(v_batch(i), v_clean, v_code, v_reason);

                IF v_code IS NOT NULL THEN
                    add_reject(v_rejects, v_load_id, v_batch(i).row_id, v_batch(i).appointment_id,
                               v_code, v_reason, raw_text(v_batch(i)));
                ELSE
                    BEGIN
                        v_neigh_id := get_neigh_id(v_clean.neigh);
                        v_pat_id   := get_patient_id(v_clean, v_neigh_id, v_conflicts);

                        v_idx := v_appts.COUNT + 1;
                        v_appts(v_idx).stg_row_id       := v_batch(i).row_id;
                        v_appts(v_idx).kaggle_appt_ref  := v_clean.appt_ref;
                        v_appts(v_idx).patient_id       := v_pat_id;
                        v_appts(v_idx).scheduled_date   := v_clean.sched;
                        v_appts(v_idx).appointment_date := v_clean.appt;
                        v_appts(v_idx).lead_time_days   := GREATEST(0, TRUNC(v_clean.appt) - TRUNC(v_clean.sched));
                        v_appts(v_idx).sms_received     := v_clean.sms;
                        v_appts(v_idx).status           := v_clean.status;
                    EXCEPTION
                        WHEN OTHERS THEN
                            add_reject(v_rejects, v_load_id, v_batch(i).row_id, v_batch(i).appointment_id,
                                       'LOAD_ERROR', SQLERRM, raw_text(v_batch(i)));
                    END;
                END IF;
            END LOOP;

            -- 2. FORALL insert of the accepted appointments. A row that still fails
            --    (for example a duplicate AppointmentID) goes to REJECTED_ROWS.
            v_bulk_errs := 0;
            BEGIN
                FORALL k IN 1 .. v_appts.COUNT SAVE EXCEPTIONS
                    INSERT INTO appointments (
                        kaggle_appt_ref, patient_id, doctor_id, department_id,
                        scheduled_date, appointment_date, lead_time_days,
                        sms_received, status, created_by
                    ) VALUES (
                        v_appts(k).kaggle_appt_ref, v_appts(k).patient_id, v_def_doc_id, v_def_dept_id,
                        v_appts(k).scheduled_date, v_appts(k).appointment_date, v_appts(k).lead_time_days,
                        v_appts(k).sms_received, v_appts(k).status, v_sys_user_id
                    );
            EXCEPTION
                WHEN e_forall_errors THEN
                    v_bulk_errs := SQL%BULK_EXCEPTIONS.COUNT;
                    FOR e IN 1 .. v_bulk_errs LOOP
                        v_err_idx  := SQL%BULK_EXCEPTIONS(e).ERROR_INDEX;
                        v_err_code := SQL%BULK_EXCEPTIONS(e).ERROR_CODE;
                        add_reject(v_rejects, v_load_id, v_appts(v_err_idx).stg_row_id,
                                   TO_CHAR(v_appts(v_err_idx).kaggle_appt_ref),
                                   CASE WHEN v_err_code = 1 THEN 'DUPLICATE_APPT' ELSE 'INSERT_ERROR' END,
                                   SQLERRM(-v_err_code),
                                   'AppointmentID=' || v_appts(v_err_idx).kaggle_appt_ref
                                       || ',StgRow=' || v_appts(v_err_idx).stg_row_id);
                    END LOOP;
            END;

            -- 3. FORALL insert of all rejected rows of this batch
            FORALL k IN 1 .. v_rejects.COUNT
                INSERT INTO rejected_rows (load_id, stg_row_id, source_ref, reject_code, reject_reason, raw_data)
                VALUES (v_rejects(k).load_id, v_rejects(k).stg_row_id, v_rejects(k).source_ref,
                        v_rejects(k).reject_code, v_rejects(k).reject_reason, v_rejects(k).raw_data);

            v_total_loaded   := v_total_loaded + (v_appts.COUNT - v_bulk_errs);
            v_total_rejected := v_total_rejected + v_rejects.COUNT;

            UPDATE load_log
            SET rows_read = v_total_read, rows_loaded = v_total_loaded, rows_rejected = v_total_rejected
            WHERE load_id = v_load_id;

            COMMIT;   -- one commit per batch of 1,000
        END LOOP;
        CLOSE c_stg;

        UPDATE load_log
        SET finished_at = SYSTIMESTAMP,
            rows_read = v_total_read, rows_loaded = v_total_loaded, rows_rejected = v_total_rejected,
            notes = SUBSTR('First row seen wins for patients; ' || v_conflicts
                    || ' later rows had a different age or neighborhood for the same patient. '
                    || 'All appointments assigned to the default doctor and department.', 1, 500)
        WHERE load_id = v_load_id;
        COMMIT;

        -- Back to normal: triggers on, department_stats rebuilt from the loaded data
        IF v_triggers_off THEN
            set_triggers(TRUE);
            v_triggers_off := FALSE;

            SELECT COUNT(*) INTO v_cnt FROM user_triggers WHERE trigger_name = 'TRG_SYNC_DEPT_STATS';
            IF v_cnt > 0 THEN
                EXECUTE IMMEDIATE 'BEGIN rebuild_department_stats; END;';
            END IF;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Load ' || v_load_id || ' finished: read=' || v_total_read
                             || ', loaded=' || v_total_loaded || ', rejected=' || v_total_rejected);
    EXCEPTION
        WHEN OTHERS THEN
            v_err := SUBSTR(SQLERRM, 1, 300);
            ROLLBACK;
            IF c_stg%ISOPEN THEN
                CLOSE c_stg;
            END IF;
            IF v_load_id IS NOT NULL THEN
                UPDATE load_log
                SET finished_at = SYSTIMESTAMP, notes = SUBSTR('FAILED: ' || v_err, 1, 500)
                WHERE load_id = v_load_id;
                COMMIT;
            END IF;
            IF v_triggers_off THEN
                BEGIN
                    set_triggers(TRUE);
                EXCEPTION
                    WHEN OTHERS THEN NULL;
                END;
            END IF;
            RAISE;
    END load_clean_data;

    ----------------------------------------------------------------------------
    PROCEDURE print_report(p_load_id IN NUMBER DEFAULT NULL) IS
        v_id NUMBER := p_load_id;
        r    load_log%ROWTYPE;
    BEGIN
        IF v_id IS NULL THEN
            SELECT MAX(load_id) INTO v_id FROM load_log;
        END IF;

        BEGIN
            SELECT * INTO r FROM load_log WHERE load_id = v_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20102, 'REPORT: no load found. Run pkg_etl.load_clean_data first.');
        END;

        DBMS_OUTPUT.PUT_LINE('==================== LOAD REPORT ====================');
        DBMS_OUTPUT.PUT_LINE('Load ID     : ' || r.load_id);
        DBMS_OUTPUT.PUT_LINE('Source      : ' || r.source_name);
        DBMS_OUTPUT.PUT_LINE('Started     : ' || TO_CHAR(r.started_at, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Finished    : ' || NVL(TO_CHAR(r.finished_at, 'YYYY-MM-DD HH24:MI:SS'), '(not finished)'));
        DBMS_OUTPUT.PUT_LINE('Rows read   : ' || r.rows_read);
        DBMS_OUTPUT.PUT_LINE('Rows loaded : ' || r.rows_loaded);
        DBMS_OUTPUT.PUT_LINE('Rows rejected: ' || r.rows_rejected
                             || CASE WHEN r.rows_read > 0
                                     THEN ' (' || ROUND(100 * r.rows_rejected / r.rows_read, 3) || '%)' END);
        DBMS_OUTPUT.PUT_LINE('Notes       : ' || r.notes);
        DBMS_OUTPUT.PUT_LINE('--- Rejected rows by reason ---');
        FOR x IN (SELECT reject_code, rows_rejected, sample_reason
                  FROM v_reject_summary WHERE load_id = v_id ORDER BY rows_rejected DESC)
        LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(x.reject_code, 24) || LPAD(x.rows_rejected, 8) || '   e.g. ' || SUBSTR(x.sample_reason, 1, 80));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('=====================================================');
    END print_report;

    ----------------------------------------------------------------------------
    PROCEDURE seed_demo_patient IS
    BEGIN
        INSERT INTO patients (user_id, neighborhood_id, gender, age)
        SELECT u.user_id, (SELECT MIN(neighborhood_id) FROM neighborhoods), 'F', 30
        FROM users u
        WHERE u.email = 'clarisse@gmail.com'
          AND EXISTS (SELECT 1 FROM neighborhoods)
          AND NOT EXISTS (SELECT 1 FROM patients p WHERE p.user_id = u.user_id);
        COMMIT;
    END seed_demo_patient;

END pkg_etl;
/

-- ############################################################################
-- QUICK CHECKS AFTER THE LOAD
--   SELECT COUNT(*) FROM appointments;                       -- loaded rows
--   SELECT COUNT(*) FROM rejected_rows;                      -- rejected rows
--   -- loaded + rejected must equal the staging row count:
--   SELECT (SELECT COUNT(*) FROM appointments)  + (SELECT COUNT(*) FROM rejected_rows)
--        - (SELECT COUNT(*) FROM stg_appointments_raw) AS difference FROM dual;  -- expect 0 on a first load
--   SELECT * FROM v_reject_summary ORDER BY rows_rejected DESC;
-- ############################################################################
