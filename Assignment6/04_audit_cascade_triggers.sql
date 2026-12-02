-- =====================================================================
-- FILE   : 04_audit_cascade_triggers.sql   (Phase 3)
-- Project: INSY 8311 - Assignment 6 - Guarding the Registrar Data
-- Author : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- Run 03_validation_triggers.sql first.
-- =====================================================================

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO enrollment_audit
           (audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade)
    VALUES (enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, 'I',
            NULL, :NEW.status, NULL, :NEW.score, NULL, :NEW.grade);

  ELSIF UPDATING THEN
    INSERT INTO enrollment_audit
           (audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade)
    VALUES (enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, 'U',
            :OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade);

  ELSE  -- DELETING
    INSERT INTO enrollment_audit
           (audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade)
    VALUES (enrollment_audit_seq.NEXTVAL, :OLD.enrollment_id, :OLD.student_id, :OLD.course_id, 'D',
            :OLD.status, NULL, :OLD.score, NULL, :OLD.grade, NULL);
  END IF;
END trg_enrollments_audit;
/
SHOW ERRORS TRIGGER trg_enrollments_audit

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
-- The WHEN clause can only use SQL, not package constants, so 'Active' is
-- written as a literal there. The body only runs when a student changes
-- from 'Active' to any other status. The UPDATE below fires the ENROLLMENTS
-- triggers (audit, capacity, maintenance) like any other update.
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
DECLARE
  c_dropped CONSTANT VARCHAR2(20) := 'Dropped';
BEGIN
  UPDATE enrollments
  SET    status     = c_dropped
  WHERE  student_id = :NEW.student_id
  AND    status     = reg_constants_pkg.c_enrollment_active;

  DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ': ' || SQL%ROWCOUNT ||
                       ' Active enrollment(s) set to Dropped');
END trg_students_status_cascade;
/
SHOW ERRORS TRIGGER trg_students_status_cascade

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
-- Statement level on purpose: the check needs to count ALL rows of
-- ENROLLMENTS, which a row-level trigger may not do (ORA-04091).
-- It runs once, after the whole statement, and the error undoes the statement.
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
  FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS active_cnt
            FROM   courses c
            JOIN   enrollments e ON e.course_id = c.course_id
            WHERE  e.status = reg_constants_pkg.c_enrollment_active
            GROUP  BY c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students)
  LOOP
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
        r.course_code || ' has ' || r.active_cnt || ' of ' || r.max_students ||
        ' seats taken');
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
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
-- Why statement level: the decision depends only on one global flag, not on
-- any row. Checking once per statement is enough, it stops the statement
-- before any row is touched, and it also blocks statements that would
-- change zero rows.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
                                'ENROLLMENTS cannot be changed right now');
  END IF;
END trg_enrollments_maintenance;
/
SHOW ERRORS TRIGGER trg_enrollments_maintenance

-- ---------------------------------------------------------------------
-- Status of the four triggers
-- ---------------------------------------------------------------------
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                        'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
ORDER  BY trigger_name;

-- ---------------------------------------------------------------------
-- Quick test (everything is undone by the ROLLBACK at the end)
-- ---------------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
  v_enr NUMBER;

  PROCEDURE chk (p_test IN VARCHAR2, p_expected IN PLS_INTEGER,
                 p_code IN NUMBER,   p_msg IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_test || CASE WHEN p_code = p_expected THEN ' PASS ' ELSE ' FAIL ' END || p_msg);
  END chk;
BEGIN
  -- audit: insert, update, delete of one enrollment
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (enrollment_seq.NEXTVAL, 1010, 103)
  RETURNING enrollment_id INTO v_enr;
  UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_enr;
  DELETE FROM enrollments WHERE enrollment_id = v_enr;

  FOR r IN (SELECT action, old_score, new_score, old_grade, new_grade
            FROM   enrollment_audit WHERE enrollment_id = v_enr ORDER BY audit_id)
  LOOP
    DBMS_OUTPUT.PUT_LINE('AUDIT ' || r.action || ' | score ' || NVL(TO_CHAR(r.old_score),'NULL') ||
                         ' -> ' || NVL(TO_CHAR(r.new_score),'NULL') ||
                         ' | grade ' || NVL(r.old_grade,'NULL') || ' -> ' || NVL(r.new_grade,'NULL'));
  END LOOP;

  -- cascade: Active -> Suspended drops the Active enrollments
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

  -- capacity: course 115 full, one more Active enrollment must fail
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1020, 115);
    DBMS_OUTPUT.PUT_LINE('CAPACITY FAIL: no error');
  EXCEPTION WHEN OTHERS THEN
    chk('CAPACITY', trg_support_pkg.c_err_course_full, SQLCODE, SQLERRM);
  END;

  -- maintenance mode
  trg_support_pkg.set_maintenance_mode(TRUE);
  BEGIN
    DELETE FROM enrollments WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('MAINTENANCE FAIL: no error');
  EXCEPTION WHEN OTHERS THEN
    chk('MAINTENANCE', trg_support_pkg.c_err_maintenance_mode, SQLCODE, SQLERRM);
  END;
  trg_support_pkg.set_maintenance_mode(FALSE);

  ROLLBACK;
END;
/

-- ---------------------------------------------------------------------
-- README QUESTION 1 EXPERIMENT
-- Capacity check inside a ROW-level BEFORE INSERT trigger, tested with an
-- INSERT ... SELECT of two rows. The trigger is temporary and is dropped
-- at the end. Take a screenshot of the printed error.
-- ---------------------------------------------------------------------
BEGIN
  EXECUTE IMMEDIATE q'[CREATE OR REPLACE TRIGGER trg_cap_experiment
    BEFORE INSERT ON enrollments
    FOR EACH ROW
    DECLARE
      v_active NUMBER;
      v_max    NUMBER;
    BEGIN
      SELECT COUNT(*) INTO v_active FROM enrollments
      WHERE  course_id = :NEW.course_id AND status = 'Active';
      SELECT max_students INTO v_max FROM courses WHERE course_id = :NEW.course_id;
      IF v_active >= v_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'experiment');
      END IF;
    END;]';

  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    SELECT enrollment_seq.NEXTVAL, student_id, 112
    FROM   students
    WHERE  student_id IN (1031, 1032);
    DBMS_OUTPUT.PUT_LINE('No error (unexpected)');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE(SQLERRM);
  END;

  ROLLBACK;
  EXECUTE IMMEDIATE 'DROP TRIGGER trg_cap_experiment';
END;
/