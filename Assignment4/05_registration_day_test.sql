/* ============================================================================
   ASSIGNMENT 4 - THE AUCA REGISTRAR MODULE
   Script  : 05_registration_day_test.sql   (Phase 4 - Integration test)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   How it works:
     Steps 1-5 run in one anonymous block, Step 6 is plain SQL, Step 7 is the
     ROLLBACK plus verification SQL. Nothing in between commits (no DDL, and
     no procedure commits - R9), so all steps are ONE transaction and the
     script gives the same results every time it is run.
     Run it with F5 (Run Script) in SQL Developer, or @ in SQL*Plus, with
     autocommit OFF (the default).
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- Highest log_id that existed before the test, used to identify "this run".
VARIABLE v_start_log_id NUMBER

DECLARE
  v_msg            VARCHAR2(400);
  v_old            students.gpa%TYPE;
  v_new            students.gpa%TYPE;
  v_enrollment_id  enrollments.enrollment_id%TYPE;
BEGIN
  SELECT NVL(MAX(log_id), 0) INTO :v_start_log_id FROM registrar_log;

  -- ------------------------------------------------------------------
  -- Step 1: test conditions
  -- ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('=== STEP 1: Test conditions ===');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  DBMS_OUTPUT.PUT_LINE('Student 1049 set to Suspended (' || SQL%ROWCOUNT || ' row)');
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('Course 115 max_students set to 3 (' || SQL%ROWCOUNT || ' row)');

  -- ------------------------------------------------------------------
  -- Step 2: enrollment requests (T1 - T7)
  -- ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 2: Enrollment requests ===');
  FOR r IN (SELECT 1 AS seq, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
            SELECT 2, 1001, 101 FROM dual UNION ALL
            SELECT 3, 1016, 110 FROM dual UNION ALL
            SELECT 4, 1049, 104 FROM dual UNION ALL
            SELECT 5, 1020, 115 FROM dual UNION ALL
            SELECT 6, 9999, 101 FROM dual UNION ALL
            SELECT 7, 1030, 999 FROM dual
            ORDER BY 1)
  LOOP
    pr_enroll_student(r.student_id, r.course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE('T' || r.seq || '  Enroll ' || r.student_id
                         || ' in ' || r.course_id || ' -> ' || v_msg);
  END LOOP;

  -- ------------------------------------------------------------------
  -- Step 3: scores (T8 - T11)
  -- ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 3: Scores ===');

  -- T8: the new enrollment's ID is looked up, never typed.
  SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
   WHERE student_id = 1010
     AND course_id  = 103;

  pr_record_score(v_enrollment_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('T8   Score 87.3 for 1010 in 103 (enrollment '
                       || v_enrollment_id || ') -> ' || v_msg);

  pr_record_score(3, 91.2, v_msg);
  DBMS_OUTPUT.PUT_LINE('T9   Score 91.2 for enrollment 3    -> ' || v_msg);

  pr_record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('T10  Score 105 for enrollment 5     -> ' || v_msg);

  pr_record_score(9999, 80, v_msg);
  DBMS_OUTPUT.PUT_LINE('T11  Score 80 for enrollment 9999   -> ' || v_msg);

  -- ------------------------------------------------------------------
  -- Step 4: GPA (T12 - T13)
  -- ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 4: GPA ===');
  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T12  GPA of 1001: ' || TO_CHAR(v_old, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
  pr_recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T13  GPA of 1010: ' || TO_CHAR(v_old, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  -- ------------------------------------------------------------------
  -- Step 5: report
  -- ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 5: Report ===');
  pr_course_report('Computer Science');
END;
/

-- --------------------------------------------------------------------
-- Step 6: verification (still inside the same transaction)
-- --------------------------------------------------------------------
PROMPT === STEP 6: Log rows per action for this run (T14) ===
SELECT action, COUNT(*) AS row_count
  FROM registrar_log
 WHERE log_id > :v_start_log_id
 GROUP BY action
 ORDER BY CASE action
            WHEN 'ENROLL'          THEN 1
            WHEN 'ENROLL_REJECTED' THEN 2
            WHEN 'SCORE'           THEN 3
            WHEN 'SCORE_REJECTED'  THEN 4
            WHEN 'GPA_UPDATE'      THEN 5
          END;

-- Full log of the run, for the report
SELECT log_id, action, student_id, course_id, details, logged_by,
       TO_CHAR(logged_at, 'YYYY-MM-DD HH24:MI:SS') AS logged_at
  FROM registrar_log
 WHERE log_id > :v_start_log_id
 ORDER BY log_id;

PROMPT === STEP 6: Status of the module objects ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
   AND (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
 ORDER BY object_type, object_name;

-- --------------------------------------------------------------------
-- Step 7: clean up (T15)
-- --------------------------------------------------------------------
PROMPT === STEP 7: ROLLBACK and verification ===
ROLLBACK;

-- expect 75
SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;

-- expect 0
SELECT COUNT(*) AS test_log_rows_after_rollback
  FROM registrar_log
 WHERE log_id > :v_start_log_id;

-- test conditions from Step 1 are undone as well
SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, max_students FROM courses WHERE course_id = 115;
