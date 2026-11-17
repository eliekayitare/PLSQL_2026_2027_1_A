-- =====================================================================
-- Assignment 6 - Script 04 : audit, cascade and statement-level
--                            triggers (Phase 3)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : writes one ENROLLMENT_AUDIT row per inserted, updated or
--           deleted enrollment, with old and new values
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action enrollment_audit.action%TYPE;
BEGIN
    v_action := CASE
                    WHEN INSERTING THEN trg_support_pkg.c_audit_insert
                    WHEN UPDATING  THEN trg_support_pkg.c_audit_update
                    ELSE                trg_support_pkg.c_audit_delete
                END;

    -- on INSERT every :OLD value is NULL, on DELETE every :NEW value is
    -- NULL, so the same statement covers all three events.
    -- changed_by / changed_at come from the column DEFAULTs.
    INSERT INTO enrollment_audit
        (audit_id, enrollment_id, student_id, course_id, action,
         old_status, new_status, old_score, new_score, old_grade, new_grade)
    VALUES
        (enrollment_audit_seq.NEXTVAL,
         NVL(:NEW.enrollment_id, :OLD.enrollment_id),
         NVL(:NEW.student_id,    :OLD.student_id),
         NVL(:NEW.course_id,     :OLD.course_id),
         v_action,
         :OLD.status, :NEW.status,
         :OLD.score,  :NEW.score,
         :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : when a student stops being Active, all of his or her
--           Active enrollments become Dropped
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- Note    : a WHEN clause is a SQL condition and cannot read package
--           constants, so 'Active' is written here once. The UPDATE
--           below fires the ENROLLMENTS triggers (maintenance, audit,
--           capacity); none of them reads STUDENTS, so there is no
--           mutating-table error.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
    SET    status     = trg_support_pkg.c_enr_dropped
    WHERE  student_id = :NEW.student_id
    AND    status     = reg_constants_pkg.c_enrollment_active;

    DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now ' || :NEW.status
                         || ': ' || SQL%ROWCOUNT || ' Active enrollment(s) set to '
                         || trg_support_pkg.c_enr_dropped);
END trg_students_status_cascade;
/

-- =====================================================================
-- README question 1 experiment: the R4 capacity check in a ROW trigger.
-- A throw-away copy of the check is put in a BEFORE INSERT row trigger
-- on ENROLLMENTS and tested with INSERT ... SELECT. Reading ENROLLMENTS
-- from its own row trigger raises ORA-04091 (mutating table).
-- The experiment trigger is dropped straight after.
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_capacity_experiment
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_active NUMBER;
    v_max    courses.max_students%TYPE;
BEGIN
    SELECT COUNT(*) INTO v_active
    FROM   enrollments                       -- the table being changed
    WHERE  course_id = :NEW.course_id
    AND    status    = reg_constants_pkg.c_enrollment_active;

    SELECT max_students INTO v_max
    FROM   courses
    WHERE  course_id = :NEW.course_id;

    IF v_active >= v_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full);
    END IF;
END;
/

BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    SELECT enrollment_seq.NEXTVAL, 1010, 103 FROM dual;
    DBMS_OUTPUT.PUT_LINE('Experiment: insert accepted (unexpected)');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Experiment error stack:');
        DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_STACK);
END;
/

ROLLBACK;
DROP TRIGGER trg_capacity_experiment;

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : after the whole INSERT / UPDATE statement, looks for any
--           course with more Active enrollments than max_students and
--           undoes the statement if one is found
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- Note    : a statement-level trigger may read ENROLLMENTS, because the
--           statement has finished changing it (no ORA-04091), and it
--           also covers multi-row statements such as INSERT ... SELECT
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    FOR r IN (SELECT c.course_code,
                     c.max_students,
                     COUNT(*) AS active_count
              FROM   courses c
                     JOIN enrollments e
                       ON  e.course_id = c.course_id
                       AND e.status    = reg_constants_pkg.c_enrollment_active
              GROUP  BY c.course_id, c.course_code, c.max_students
              HAVING COUNT(*) > c.max_students)
    LOOP
        -- the first course found stops the statement; Oracle then
        -- undoes the whole INSERT / UPDATE
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' || r.active_count || ' Active enrollments for '
            || r.max_students || ' seats');
    END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : while maintenance mode is on, rejects every INSERT, UPDATE
--           and DELETE statement on ENROLLMENTS
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- Why statement level: the rule is about the statement, not about any
-- row's values. A statement trigger checks the flag once per statement
-- (a row trigger would check it once for every row), it fires before
-- any row is touched, and it fires even when the statement affects
-- zero rows, so nothing at all can happen while maintenance is on.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
            CASE
                WHEN INSERTING THEN 'INSERT'
                WHEN UPDATING  THEN 'UPDATE'
                ELSE                'DELETE'
            END || ' on ENROLLMENTS is not allowed');
    END IF;
END trg_enrollments_maintenance;
/

-- ---------------------------------------------------------------------
-- Compilation check: all eight triggers VALID and ENABLED, and the
-- experiment trigger gone
-- ---------------------------------------------------------------------
SELECT t.trigger_name, t.table_name, t.trigger_type, t.triggering_event,
       t.status AS enabled, o.status AS compiled
FROM   user_triggers t
       JOIN user_objects o
         ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
ORDER  BY t.table_name, t.trigger_name;
