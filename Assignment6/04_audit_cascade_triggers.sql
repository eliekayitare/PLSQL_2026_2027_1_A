/* ============================================================================
   ASSIGNMENT 6 - GUARDING THE REGISTRAR DATA (TRIGGERS)
   Script  : 04_audit_cascade_triggers.sql   (Phase 3 - audit, cascade and
             statement-level triggers)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Purpose : one ENROLLMENT_AUDIT row per inserted, updated or deleted
--           enrollment, with the old and new status, score and grade.
--           AFTER, so it records the final values written by the BEFORE
--           triggers (rounded score, derived grade).
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action enrollment_audit.action%TYPE;
BEGIN
  v_action := CASE
                WHEN INSERTING THEN 'I'
                WHEN UPDATING  THEN 'U'
                ELSE                'D'
              END;

  -- For an INSERT the :OLD values are NULL, for a DELETE the :NEW values are.
  INSERT INTO enrollment_audit
         (audit_id, enrollment_id, student_id, course_id, action,
          old_status, new_status, old_score, new_score, old_grade, new_grade,
          changed_by, changed_at)
  VALUES (enrollment_audit_seq.NEXTVAL,
          NVL(:NEW.enrollment_id, :OLD.enrollment_id),
          NVL(:NEW.student_id,    :OLD.student_id),
          NVL(:NEW.course_id,     :OLD.course_id),
          v_action,
          :OLD.status, :NEW.status,
          :OLD.score,  :NEW.score,
          :OLD.grade,  :NEW.grade,
          USER, SYSTIMESTAMP);
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Purpose : when a student stops being Active, his or her Active
--           enrollments become 'Dropped'. These UPDATEs fire the
--           ENROLLMENTS triggers too (audit, capacity, maintenance).
--           The WHEN clause is a SQL condition and cannot reference a
--           package constant, so 'Active' is written there as a literal;
--           the body uses the constants.
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
  UPDATE enrollments
     SET status = trg_support_pkg.c_enroll_dropped
   WHERE student_id = :NEW.student_id
     AND status     = reg_constants_pkg.c_enroll_active;

  DBMS_OUTPUT.PUT_LINE('trg_students_status_cascade: student ' || :NEW.student_id
                       || ' is now ' || :NEW.status || ' - ' || SQL%ROWCOUNT
                       || ' enrollment(s) set to ' || trg_support_pkg.c_enroll_dropped);
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Purpose : after the whole statement, looks for any course with more
--           Active enrollments than max_students (GROUP BY / HAVING) and
--           raises -20103; the failed statement is then undone. A
--           statement-level trigger may query ENROLLMENTS because the table
--           is no longer changing when it fires (no ORA-04091).
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
  FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS active_count
              FROM enrollments e
              JOIN courses c ON c.course_id = e.course_id
             WHERE e.status = reg_constants_pkg.c_enroll_active
             GROUP BY c.course_id, c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students)
  LOOP
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
      r.course_code || ' has ' || r.active_count || ' of ' || r.max_students
      || ' seats taken');
  END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Purpose : rejects every change to ENROLLMENTS (-20108) while maintenance
--           mode is on.
-- Why statement level: the rule is about the STATEMENT, not about any
--   particular row. A statement-level trigger runs once, before any row is
--   touched, so the statement is stopped immediately - even an UPDATE or
--   DELETE that matches no rows. A row-level trigger would run once per row
--   (wasted work) and would never fire for a statement that matches 0 rows.
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
      'no INSERT, UPDATE or DELETE on ENROLLMENTS until the Registrar switches it off');
  END IF;
END trg_enrollments_maintenance;
/

SHOW ERRORS

-- ============================================================================
-- README question 1: the capacity check as a ROW-level trigger
-- ----------------------------------------------------------------------------
-- First attempt: count the Active enrollments of the course inside a BEFORE
-- INSERT ... FOR EACH ROW trigger. It is created as a separate demo trigger
-- so that the real trg_enrollments_before_insert stays correct, tested with
-- an INSERT ... SELECT, and dropped again.
-- (A single-row INSERT ... VALUES does not show the problem: Oracle makes an
-- exception for it. A multi-row statement such as INSERT ... SELECT does.)
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_capacity_rowlevel_demo
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_active NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_active          -- reads the table being changed
    FROM enrollments
   WHERE course_id = :NEW.course_id
     AND status    = reg_constants_pkg.c_enroll_active;
END;
/

BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  SELECT enrollment_seq.NEXTVAL, 1010, 103 FROM dual;
  DBMS_OUTPUT.PUT_LINE('Row-level capacity check: no error (unexpected)');
  ROLLBACK;
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Row-level capacity check with INSERT ... SELECT:');
    DBMS_OUTPUT.PUT_LINE(SQLERRM);
    ROLLBACK;
END;
/

DROP TRIGGER trg_capacity_rowlevel_demo;

-- ============================================================================
-- Phase 3 quick checks (rolled back)
-- ============================================================================
VARIABLE v_audit_start NUMBER

DECLARE
  v_id enrollments.enrollment_id%TYPE;
BEGIN
  SELECT NVL(MAX(audit_id), 0) INTO :v_audit_start FROM enrollment_audit;

  -- Cascade: 1049 has one Active enrollment
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

  -- Audit: insert, update, delete one enrollment
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (enrollment_seq.NEXTVAL, 1010, 103)
  RETURNING enrollment_id INTO v_id;
  UPDATE enrollments SET score = 77.2 WHERE enrollment_id = v_id;
  DELETE FROM enrollments WHERE enrollment_id = v_id;

  -- Capacity: course 115 has 3 Active enrollments
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1020, 115);
    DBMS_OUTPUT.PUT_LINE('capacity -> FAIL (no error)');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('capacity -> '
        || CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full THEN 'PASS ' ELSE 'FAIL ' END
        || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
  END;

  -- Maintenance mode
  trg_support_pkg.set_maintenance_mode(TRUE);
  BEGIN
    DELETE FROM enrollments WHERE enrollment_id = -1;   -- matches no row
    DBMS_OUTPUT.PUT_LINE('maintenance -> FAIL (no error)');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('maintenance -> '
        || CASE WHEN SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN 'PASS ' ELSE 'FAIL ' END
        || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
  END;
  trg_support_pkg.set_maintenance_mode(FALSE);
END;
/

COLUMN old_status FORMAT A10
COLUMN new_status FORMAT A10
SELECT audit_id, enrollment_id, student_id, course_id, action,
       old_status, new_status, old_score, new_score, old_grade, new_grade
  FROM enrollment_audit
 WHERE audit_id > :v_audit_start
 ORDER BY audit_id;

ROLLBACK;
