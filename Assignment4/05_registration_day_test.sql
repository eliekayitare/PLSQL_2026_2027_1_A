-- SCRIPT  : 05_registration_day_test.sql   (Phase 4 - Integration test)
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Project : Assignment 4 - The AUCA Registrar Module
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- Run as  : LECTURER on XEPDB1 (after 01 to 04)
-- Design  : steps 1-6 run in ONE transaction (no COMMIT, no DDL in between)
--           and step 7 ends with ROLLBACK, so the script can be re-run
--           any number of times with identical results.

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- Start from a clean transaction (discards leftovers of an aborted earlier run)
ROLLBACK;

-- Baseline before the test: 75 enrollments, empty log
SELECT (SELECT COUNT(*) FROM enrollments) AS enrollments_before,
       (SELECT COUNT(*) FROM registrar_log) AS log_rows_before
FROM   dual;

-- Steps 1 to 5

DECLARE
  v_message VARCHAR2(200);
  v_enr_id  enrollments.enrollment_id%TYPE;
  v_old     students.gpa%TYPE;
  v_new     students.gpa%TYPE;
BEGIN
 
  DBMS_OUTPUT.PUT_LINE('=== STEP 1: test conditions ===');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  DBMS_OUTPUT.PUT_LINE('Student 1049 suspended (rows updated: ' || SQL%ROWCOUNT || ')');
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('Course 115 capacity set to 3 (rows updated: ' || SQL%ROWCOUNT || ')');

  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 2: enrollment requests ===');
  FOR r IN (SELECT 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
            SELECT 'T2', 1001, 101 FROM dual UNION ALL
            SELECT 'T3', 1016, 110 FROM dual UNION ALL
            SELECT 'T4', 1049, 104 FROM dual UNION ALL
            SELECT 'T5', 1020, 115 FROM dual UNION ALL
            SELECT 'T6', 9999, 101 FROM dual UNION ALL
            SELECT 'T7', 1030, 999 FROM dual) LOOP
    pr_enroll_student(r.student_id, r.course_id, v_message);
    DBMS_OUTPUT.PUT_LINE(r.test_id || '  Enroll ' || r.student_id || ' in ' || r.course_id
                         || '  ->  ' || v_message);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 3: scores ===');
  -- the enrollment_id of the new enrollment is looked up, not typed
  SELECT enrollment_id
  INTO   v_enr_id
  FROM   enrollments
  WHERE  student_id = 1010
  AND    course_id  = 103;

  pr_record_score(v_enr_id, 87.3, v_message);
  DBMS_OUTPUT.PUT_LINE('T8   Score 87.3 for 1010 in 103 (enrollment ' || v_enr_id || ')  ->  ' || v_message);

  pr_record_score(3, 91.2, v_message);
  DBMS_OUTPUT.PUT_LINE('T9   Score 91.2 for enrollment 3  ->  ' || v_message);

  pr_record_score(5, 105, v_message);
  DBMS_OUTPUT.PUT_LINE('T10  Score 105 for enrollment 5  ->  ' || v_message);

  pr_record_score(9999, 80, v_message);
  DBMS_OUTPUT.PUT_LINE('T11  Score 80 for enrollment 9999  ->  ' || v_message);

  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 4: GPA recalculation ===');
  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T12  GPA of 1001: ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  pr_recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T13  GPA of 1010: ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 5: report ===');
  pr_course_report('Computer Science');
END;
/

-- STEP 6: verification (still inside the same transaction)

-- T14: rows per action written during this run
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
GROUP  BY action
ORDER  BY action;

-- The individual log rows (who / what / when)
SELECT log_id, action, student_id, course_id, details, logged_by,
       TO_CHAR(logged_at, 'YYYY-MM-DD HH24:MI:SS') AS logged_at
FROM   registrar_log
ORDER  BY log_id;

-- Every function and procedure must be VALID
SELECT object_type, object_name, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;

-- State during the test: 76 enrollments (75 + the new one)
SELECT COUNT(*) AS enrollments_during_test FROM enrollments;

-- STEP 7: clean up

ROLLBACK;

-- T15: 75 enrollments, no log rows from the test
SELECT (SELECT COUNT(*) FROM enrollments)  AS enrollments_after_rollback,
       (SELECT COUNT(*) FROM registrar_log) AS log_rows_after_rollback
FROM   dual;

-- Test conditions are undone too: 1049 Active, course 115 back to 35 seats,
-- GPAs back to 3.80 / 2.80
SELECT (SELECT status       FROM students WHERE student_id = 1049) AS status_1049,
       (SELECT max_students FROM courses  WHERE course_id  = 115)  AS max_students_115,
       (SELECT gpa          FROM students WHERE student_id = 1001) AS gpa_1001,
       (SELECT gpa          FROM students WHERE student_id = 1010) AS gpa_1010
FROM   dual;
