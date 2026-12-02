-- =====================================================================
-- FILE    : 04_audit_cascade_triggers.sql        (Phase 3)
-- Purpose : audit trail, status cascade and the statement-level triggers
--           (+ the README question 1 experiment on the mutating table)
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Purpose : one ENROLLMENT_AUDIT row per inserted, updated or deleted
--           enrollment with the old and new status, score and grade.
--           AFTER, so it records the values that were really stored
--           (after the BEFORE triggers rounded the score / set the grade).
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action enrollment_audit.action%TYPE;
BEGIN
    IF INSERTING THEN
        v_action := trg_support_pkg.c_audit_insert;
    ELSIF UPDATING THEN
        v_action := trg_support_pkg.c_audit_update;
    ELSE
        v_action := trg_support_pkg.c_audit_delete;
    END IF;

    -- for an INSERT all :OLD values are NULL, for a DELETE all :NEW values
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
SHOW ERRORS TRIGGER trg_enrollments_audit

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Purpose : when a student stops being 'Active', all of his or her Active
--           enrollments become 'Dropped'. The UPDATE below fires the
--           ENROLLMENTS triggers too (audit, capacity, maintenance).
-- Note    : a WHEN clause is plain SQL and cannot read package constants,
--           so 'Active' is written here as a literal (the only place).
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
    SET    status     = trg_support_pkg.c_enroll_dropped
    WHERE  student_id = :NEW.student_id
    AND    status     = reg_constants_pkg.c_enroll_active;

    DBMS_OUTPUT.PUT_LINE('trg_students_status_cascade: student ' || :NEW.student_id
                         || ' is now ' || :NEW.status || ' - '
                         || SQL%ROWCOUNT || ' enrollment(s) set to '
                         || trg_support_pkg.c_enroll_dropped);
END trg_students_status_cascade;
/
SHOW ERRORS TRIGGER trg_students_status_cascade

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Purpose : after the whole statement has finished, look for any course
--           with more Active enrollments than max_students. If one is
--           found the error undoes the whole statement.
--           Statement level, so it may query ENROLLMENTS (no ORA-04091)
--           and it sees the table after ALL rows of the statement.
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    FOR r IN (SELECT c.course_code,
                     c.max_students,
                     COUNT(*) AS active_count
              FROM   enrollments e
                     JOIN courses c ON c.course_id = e.course_id
              WHERE  e.status = reg_constants_pkg.c_enroll_active
              GROUP  BY c.course_code, c.max_students
              HAVING COUNT(*) > c.max_students)
    LOOP
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' || r.active_count || ' Active enrollments for '
            || r.max_students || ' seats');
    END LOOP;
END trg_enrollments_capacity;
/
SHOW ERRORS TRIGGER trg_enrollments_capacity

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Purpose : while maintenance mode is on, no statement may change
--           ENROLLMENTS.
-- Why statement level: the rule is about the statement, not about any
--   particular row. A statement-level BEFORE trigger runs exactly once,
--   before a single row is touched, so the check costs one call however
--   many rows the statement would change, and it also blocks statements
--   that would change 0 rows. A row-level trigger would repeat the same
--   check for every row and would not fire at all for 0 rows.
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
            'ENROLLMENTS is read-only until the Registrar switches maintenance mode off');
    END IF;
END trg_enrollments_maintenance;
/
SHOW ERRORS TRIGGER trg_enrollments_maintenance

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

-- =====================================================================
-- README question 1 - experiment: the capacity check (R4) in a ROW-level
-- BEFORE INSERT trigger on ENROLLMENTS.
-- This is the check we would have put into trg_enrollments_before_insert.
-- It is created as a separate, temporary trigger so the real
-- trg_enrollments_before_insert stays as it is; it is dropped at the end.
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_q1_capacity_row_demo
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_active PLS_INTEGER;
    v_max    courses.max_students%TYPE;
BEGIN
    -- reading ENROLLMENTS while it is being changed -> ORA-04091
    SELECT COUNT(*) INTO v_active
    FROM   enrollments
    WHERE  course_id = :NEW.course_id
    AND    status    = reg_constants_pkg.c_enroll_active;

    SELECT max_students INTO v_max FROM courses WHERE course_id = :NEW.course_id;

    IF v_active >= v_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
            'course ' || :NEW.course_id || ' is full');
    END IF;
END trg_q1_capacity_row_demo;
/

-- INSERT ... SELECT (multi-row form) -> the row trigger reads the table
-- that the statement is changing
DECLARE
    v_rows PLS_INTEGER;
BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    SELECT enrollment_seq.NEXTVAL, s.student_id, 104
    FROM   students s
    WHERE  s.student_id = 1010;
    v_rows := SQL%ROWCOUNT;
    DBMS_OUTPUT.PUT_LINE('No error - ' || v_rows || ' row(s) inserted (undone below)');
    ROLLBACK;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Q1 experiment - SQLCODE = ' || SQLCODE);
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/

DROP TRIGGER trg_q1_capacity_row_demo;

-- only the eight real triggers remain
SELECT trigger_name, table_name, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;
