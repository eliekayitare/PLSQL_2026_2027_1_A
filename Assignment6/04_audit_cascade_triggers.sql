-- Phase 3 : Audit, cascade and statement-level triggers
-- ============================================================

-- ============================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : log every insert/update/delete
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : MUGISHA DAVID ID: 28351
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action CHAR(1);
BEGIN
  v_action := CASE WHEN INSERTING THEN 'I' WHEN UPDATING THEN 'U' ELSE 'D' END;
  -- :OLD is NULL on INSERT and :NEW is NULL on DELETE automatically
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

-- ============================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : drop Active enrollments when student leaves 'Active'
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : MUGISHA DAVID  ID: 28351
-- ============================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
  UPDATE enrollments
  SET    status = 'Dropped'
  WHERE  student_id = :NEW.student_id
  AND    status = 'Active';
  DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ': '
                       || SQL%ROWCOUNT || ' enrollment(s) set to Dropped');
END trg_students_status_cascade;
/

-- ============================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : no course may exceed max_students (checked after the statement)
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : MUGISHA DAVID ID: 28351
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
BEGIN
  FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS active_cnt
            FROM   enrollments e
            JOIN   courses c ON c.course_id = e.course_id
            WHERE  e.status = 'Active'
            GROUP  BY c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students)
  LOOP
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                r.course_code || ' has ' || r.active_cnt
                                || ' of ' || r.max_students || ' seats taken');
  END LOOP;
END trg_enrollments_capacity;
/

-- ============================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : block all changes while maintenance mode is on
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : MUGISHA DAVID ID: 28351
-- ============================================
-- Why statement level: the rule concerns the operation as a whole, not any row.
-- It must fire exactly once, before any row is touched, and must also block a
-- statement that would affect zero rows; a row trigger would do repeated work.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
                                'ENROLLMENTS is read-only right now');
  END IF;
END trg_enrollments_maintenance;
/
