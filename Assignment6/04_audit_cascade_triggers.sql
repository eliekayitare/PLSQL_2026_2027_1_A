-- ============================================================
-- Assignment 6 - Phase 3: Audit, cascade and statement-level triggers
-- Author : Ntwari Bukombe Fiston | ID: 29703
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : record every change in ENROLLMENT_AUDIT
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Ntwari Bukombe Fiston | ID: 29703
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action CHAR(1);
BEGIN
  v_action := CASE WHEN INSERTING THEN 'I'
                   WHEN UPDATING  THEN 'U'
                   ELSE 'D' END;

  INSERT INTO enrollment_audit
    (audit_id, enrollment_id, student_id, course_id, action,
     old_status, new_status, old_score, new_score, old_grade, new_grade)
  VALUES
    (enrollment_audit_seq.NEXTVAL,
     COALESCE(:NEW.enrollment_id, :OLD.enrollment_id),
     COALESCE(:NEW.student_id,    :OLD.student_id),
     COALESCE(:NEW.course_id,     :OLD.course_id),
     v_action,
     :OLD.status, :NEW.status,
     :OLD.score,  :NEW.score,
     :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/
SHOW ERRORS TRIGGER trg_enrollments_audit

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : drop Active enrollments when a student stops being Active
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Ntwari Bukombe Fiston | ID: 29703
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
  UPDATE enrollments
  SET    status = 'Dropped'
  WHERE  student_id = :NEW.student_id
  AND    status = 'Active';

  DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ': ' || SQL%ROWCOUNT ||
                       ' enrollment(s) set to Dropped');
END trg_students_status_cascade;
/
SHOW ERRORS TRIGGER trg_students_status_cascade

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : no course may exceed max_students (checked after the statement)
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Ntwari Bukombe Fiston | ID: 29703
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
  v_code  courses.course_code%TYPE;
  v_taken NUMBER;
  v_max   NUMBER;
BEGIN
  -- One query for all courses; statement level, so the table is not mutating.
  SELECT course_code, taken, max_students
  INTO   v_code, v_taken, v_max
  FROM  (SELECT c.course_code, COUNT(*) AS taken, c.max_students
         FROM   courses c
         JOIN   enrollments e ON e.course_id = c.course_id
         WHERE  e.status = 'Active'
         GROUP  BY c.course_code, c.max_students
         HAVING COUNT(*) > c.max_students
         ORDER  BY c.course_code)
  WHERE  ROWNUM = 1;

  trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
    v_code || ' has ' || v_taken || ' of ' || v_max || ' seats taken');
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    NULL;   -- every course is within its limit
END trg_enrollments_capacity;
/
SHOW ERRORS TRIGGER trg_enrollments_capacity

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : block all changes while maintenance mode is on
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Ntwari Bukombe Fiston | ID: 29703
-- ===========================================
-- Why statement level: the rule depends only on a session-wide flag, not on
-- any row's data. Checking once, before any row is touched, refuses the whole
-- statement immediately at the lowest cost, even if it affects zero rows or
-- thousands of rows.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
      'no changes to ENROLLMENTS are allowed right now');
  END IF;
END trg_enrollments_maintenance;
/
SHOW ERRORS TRIGGER trg_enrollments_maintenance
