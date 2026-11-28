-- ===========================================
-- SCRIPT : 04_audit_cascade_triggers.sql (Assignment 6, Phase 3)
-- Purpose: audit trigger, cascade trigger and the two statement-level triggers
-- Author : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===================== PART A: the four triggers =====================

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : record every change of an enrollment in ENROLLMENT_AUDIT
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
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

  -- :OLD is empty for an insert and :NEW is empty for a delete, so COALESCE finds the keys.
  -- changed_by and changed_at are filled by the defaults of the table.
  INSERT INTO enrollment_audit
         (audit_id, enrollment_id, student_id, course_id, action,
          old_status, new_status, old_score, new_score, old_grade, new_grade)
  VALUES (enrollment_audit_seq.NEXTVAL,
          COALESCE(:NEW.enrollment_id, :OLD.enrollment_id),
          COALESCE(:NEW.student_id,    :OLD.student_id),
          COALESCE(:NEW.course_id,     :OLD.course_id),
          v_action,
          :OLD.status, :NEW.status,
          :OLD.score,  :NEW.score,
          :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : drop the Active enrollments of a student who is no longer Active
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW, with WHEN
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
-- a WHEN clause accepts only SQL, so the status is written as a literal here
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
  UPDATE enrollments
  SET    status = 'Dropped'
  WHERE  student_id = :NEW.student_id
  AND    status     = reg_constants_pkg.c_enroll_active;

  DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now ' || :NEW.status || ': '
                       || SQL%ROWCOUNT || ' enrollment(s) set to Dropped');
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : reject a statement that leaves a course with more Active enrollments than seats
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
  -- At statement level ENROLLMENTS is no longer mutating, so it can be counted here.
  -- The first course found stops the statement, and Oracle undoes the whole statement.
  FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS taken
            FROM   courses c
            JOIN   enrollments e ON e.course_id = c.course_id
            WHERE  e.status = reg_constants_pkg.c_enroll_active
            GROUP BY c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students
            ORDER BY c.course_code)
  LOOP
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
        r.course_code || ' has ' || r.taken || ' Active enrollments for ' || r.max_students || ' seats');
  END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : block every change of ENROLLMENTS while maintenance mode is on
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  -- Statement level is the right level: the rule is about the statement, not about a row.
  -- It is checked once, before any row is touched, and also when the statement
  -- would change no row at all. A row-level trigger would run once for every row.
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
                                'ENROLLMENTS cannot be changed now');
  END IF;
END trg_enrollments_maintenance;
/

SHOW ERRORS TRIGGER trg_enrollments_audit
SHOW ERRORS TRIGGER trg_students_status_cascade
SHOW ERRORS TRIGGER trg_enrollments_capacity
SHOW ERRORS TRIGGER trg_enrollments_maintenance

COLUMN trigger_name     FORMAT A30
COLUMN table_name       FORMAT A12
COLUMN trigger_type     FORMAT A16
COLUMN triggering_event FORMAT A28
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER BY table_name, trigger_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'TRIGGER'
ORDER BY object_name;

-- ===================== PART B: audit of insert, update and delete (R7) =====================
-- Plain SQL. Everything stays uncommitted and is undone by the ROLLBACK of part C.
COLUMN action     FORMAT A6
COLUMN old_status FORMAT A10
COLUMN new_status FORMAT A10
COLUMN old_grade  FORMAT A9
COLUMN new_grade  FORMAT A9
COLUMN changed_by FORMAT A10

PROMPT === R7: insert, update and delete one enrollment ===
INSERT INTO enrollments (enrollment_id, student_id, course_id)
VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1010, 103);

UPDATE enrollments SET score = 87.3
WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);

DELETE FROM enrollments
WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);

SELECT audit_id, enrollment_id, student_id, course_id, action,
       old_status, new_status, old_score, new_score, old_grade, new_grade, changed_by
FROM   enrollment_audit
WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollment_audit)
ORDER BY audit_id;

-- ===================== PART C: cascade, capacity, maintenance, then ROLLBACK =====================
PROMPT === G7: student 1049 stops being Active ===
SELECT enrollment_id, course_id, status
FROM   enrollments
WHERE  student_id = 1049
ORDER BY enrollment_id;

UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

SELECT enrollment_id, course_id, status
FROM   enrollments
WHERE  student_id = 1049
ORDER BY enrollment_id;

PROMPT === The cascade is audited too ===
SELECT audit_id, enrollment_id, action, old_status, new_status
FROM   enrollment_audit
WHERE  student_id = 1049
ORDER BY audit_id;

PROMPT === G10: course 115 has no free seat ===
UPDATE courses
SET    max_students = (SELECT COUNT(*) FROM enrollments
                       WHERE  course_id = 115 AND status = 'Active')
WHERE  course_id = 115;

BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1020, 115);
  DBMS_OUTPUT.PUT_LINE('G10 FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G10 ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full
                                        THEN 'PASS' ELSE 'FAIL' END || ' - ' || SQLERRM);
END;
/

PROMPT === G16: maintenance mode on ===
DECLARE
  v_code NUMBER;
  v_msg  VARCHAR2(400);
BEGIN
  trg_support_pkg.set_maintenance_mode(TRUE);
  DELETE FROM enrollments WHERE enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);
  trg_support_pkg.set_maintenance_mode(FALSE);
  DBMS_OUTPUT.PUT_LINE('G16 FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    v_code := SQLCODE;
    v_msg  := SQLERRM;
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('G16 ' || CASE WHEN v_code = trg_support_pkg.c_err_maintenance_mode
                                        THEN 'PASS' ELSE 'FAIL' END || ' - ' || v_msg);
END;
/

ROLLBACK;

PROMPT === After ROLLBACK: the data is back ===
SELECT (SELECT COUNT(*) FROM enrollments)       AS enrollments,
       (SELECT COUNT(*) FROM students)          AS students,
       (SELECT max_students FROM courses WHERE course_id = 115) AS course_115_seats,
       (SELECT status FROM students WHERE student_id = 1049)    AS student_1049_status,
       (SELECT COUNT(*) FROM enrollment_audit)  AS audit_rows
FROM   dual;

-- ===================== PART D: README question 1, the capacity check in a row trigger =====================
-- The experiment trigger is dropped again at the end of this part.
PROMPT === Experiment: the capacity check inside a row-level BEFORE INSERT trigger ===
CREATE OR REPLACE TRIGGER trg_try_capacity
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_taken NUMBER;
  v_seats courses.max_students%TYPE;
BEGIN
  SELECT COUNT(*) INTO v_taken
  FROM   enrollments
  WHERE  course_id = :NEW.course_id
  AND    status    = reg_constants_pkg.c_enroll_active;

  SELECT max_students INTO v_seats FROM courses WHERE course_id = :NEW.course_id;

  IF v_taken >= v_seats THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'course ' || :NEW.course_id);
  END IF;
END trg_try_capacity;
/

-- One statement that inserts two students into course 115
INSERT INTO enrollments (enrollment_id, student_id, course_id)
SELECT (SELECT MAX(enrollment_id) FROM enrollments) + ROWNUM, student_id, 115
FROM  (SELECT student_id
       FROM   students
       WHERE  status = 'Active'
       AND    gpa >= 3.0
       AND    student_id NOT IN (SELECT student_id FROM enrollments WHERE course_id = 115)
       ORDER BY student_id
       FETCH FIRST 2 ROWS ONLY);

DROP TRIGGER trg_try_capacity;

PROMPT === The same INSERT ... SELECT with the statement-level trigger ===
UPDATE courses
SET    max_students = (SELECT COUNT(*) FROM enrollments
                       WHERE  course_id = 115 AND status = 'Active')
WHERE  course_id = 115;

SELECT COUNT(*) AS enrollments_before FROM enrollments;

BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  SELECT (SELECT MAX(enrollment_id) FROM enrollments) + ROWNUM, student_id, 115
  FROM  (SELECT student_id
         FROM   students
         WHERE  status = 'Active'
         AND    gpa >= 3.0
         AND    student_id NOT IN (SELECT student_id FROM enrollments WHERE course_id = 115)
         ORDER BY student_id
         FETCH FIRST 2 ROWS ONLY);
  DBMS_OUTPUT.PUT_LINE('FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full
                              THEN 'PASS' ELSE 'FAIL' END || ' - ' || SQLERRM);
END;
/

SELECT COUNT(*) AS enrollments_after FROM enrollments;

ROLLBACK;

SELECT max_students AS course_115_seats FROM courses WHERE course_id = 115;