-- Nziza Ian | ID: 29188
SET SERVEROUTPUT ON

-- ============================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : Record every enrollment change in ENROLLMENT_AUDIT
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Nziza Ian | ID: 29188
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action enrollment_audit.action%TYPE;
BEGIN
  IF INSERTING THEN
    v_action := 'I';
  ELSIF UPDATING THEN
    v_action := 'U';
  ELSE
    v_action := 'D';
  END IF;
  INSERT INTO enrollment_audit
    (audit_id, enrollment_id, student_id, course_id, action,
     old_status, new_status, old_score, new_score, old_grade, new_grade)
  VALUES
    (enrollment_audit_seq.NEXTVAL,
     NVL(:NEW.enrollment_id, :OLD.enrollment_id),
     NVL(:NEW.student_id, :OLD.student_id),
     NVL(:NEW.course_id, :OLD.course_id),
     v_action,
     :OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade);
END trg_enrollments_audit;
/

-- ============================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : Drop a student's active enrollments when the student stops being Active
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Nziza Ian | ID: 29188
-- ============================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
  UPDATE enrollments SET status = 'Dropped'
  WHERE student_id = :NEW.student_id AND status = 'Active';
  DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ': ' || SQL%ROWCOUNT || ' enrollment(s) set to Dropped');
END trg_students_status_cascade;
/

-- ============================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : Reject any statement that leaves a course over its max_students
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Nziza Ian | ID: 29188
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
  FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS active_count
            FROM enrollments e
            JOIN courses c ON c.course_id = e.course_id
            WHERE e.status = 'Active'
            GROUP BY c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students) LOOP
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
      r.course_code || ' has ' || r.active_count || ' of ' || r.max_students || ' seats taken');
  END LOOP;
END trg_enrollments_capacity;
/

-- ============================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : Block all changes to ENROLLMENTS while maintenance mode is on
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Nziza Ian | ID: 29188
-- ============================================
-- Statement level is right because R10 is about the operation, not about a row:
-- the flag is checked once, before any row is touched, and nothing needs undoing.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
  END IF;
END trg_enrollments_maintenance;
/
