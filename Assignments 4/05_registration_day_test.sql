ID:20252SEN235  Name:murisa Francine
-- FILE    : 05_registration_day_test.sql  (Phase 4 - Registration Day
--           integration test)
-- Purpose : simulates a busy registration day using only the module's
--           functions and procedures, in ONE transaction that ends with
--           ROLLBACK, so the script gives the same results every run.
-- Tests   : T1-T15 of the assignment test tablle
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100
SET VERIFY OFF

-- remember where the log stands before the test (used in steps 6 and 7)
VARIABLE g_start_log_id NUMBER
BEGIN
  SELECT NVL(MAX(log_id), 0) INTO :g_start_log_id FROM registrar_log;
END;
/

DECLARE
  v_msg           VARCHAR2(400);
  v_enrollment_id enrollments.enrollment_id%TYPE;
  v_old_gpa       students.gpa%TYPE;
  v_new_gpa       students.gpa%TYPE;
  v_test_no       PLS_INTEGER := 0;
BEGIN
  -- Step 1: test conditions
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
  DBMS_OUTPUT.PUT_LINE('Step 1: student 1049 Suspended, course 115 max_students = 3');
  DBMS_OUTPUT.PUT_LINE('');

  -- Step 2: the seven enrollment requests (T1-T7)
  DBMS_OUTPUT.PUT_LINE('Step 2: enrollment requests');
  FOR r IN (SELECT student_id, course_id, seq FROM (
            SELECT 1010 AS student_id, 103 AS course_id, 1 AS seq FROM dual UNION ALL
            SELECT 1001, 101, 2 FROM dual UNION ALL
            SELECT 1016, 110, 3 FROM dual UNION ALL
            SELECT 1049, 104, 4 FROM dual UNION ALL
            SELECT 1020, 115, 5 FROM dual UNION ALL
            SELECT 9999, 101, 6 FROM dual UNION ALL
            SELECT 1030, 999, 7 FROM dual)
            ORDER BY seq)
  LOOP
    pr_enroll_student(r.student_id, r.course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE('  T' || r.seq || ' Enroll ' || r.student_id || ' in '
                         || r.course_id || ': ' || v_msg);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('');

  -- Step 3: scores (T8-T11)
  DBMS_OUTPUT.PUT_LINE('Step 3: scores');
  SELECT enrollment_id INTO v_enrollment_id
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;

  pr_record_score(v_enrollment_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('  T8  Score 87.3 for 1010 in 103 (enrollment '
                       || v_enrollment_id || '): ' || v_msg);
  pr_record_score(3, 91.2, v_msg);
  DBMS_OUTPUT.PUT_LINE('  T9  Score 91.2 for enrollment 3: ' || v_msg);
  pr_record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('  T10 Score 105 for enrollment 5: ' || v_msg);
  pr_record_score(9999, 80, v_msg);
  DBMS_OUTPUT.PUT_LINE('  T11 Score 80 for enrollment 9999: ' || v_msg);
  DBMS_OUTPUT.PUT_LINE('');

  -- Step 4: GPA (T12-T13)
  DBMS_OUTPUT.PUT_LINE('Step 4: GPA');
  pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('  T12 GPA of 1001: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
  pr_recalculate_gpa(p_student_id => 1010, p_old_gpa => v_old_gpa, p_new_gpa => v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('  T13 GPA of 1010: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
  DBMS_OUTPUT.PUT_LINE('');

  -- Step 5: report
  DBMS_OUTPUT.PUT_LINE('Step 5: report');
  pr_course_report('Computer Science');
END;
/

-- Step 6: verification (still inside the same transaction)
PROMPT Step 6a (T14): log rows per action for this run
COLUMN action FORMAT A20
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
WHERE  log_id > :g_start_log_id
GROUP  BY action
ORDER  BY DECODE(action, 'ENROLL', 1, 'ENROLL_REJECTED', 2, 'SCORE', 3,
                         'SCORE_REJECTED', 4, 'GPA_UPDATE', 5);

PROMPT Step 6b: status of the module objects
COLUMN object_name FORMAT A28
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND    (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER  BY object_type, object_name;

-- Step 7: clean up
ROLLBACK;

PROMPT Step 7 (T15): after ROLLBACK
SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments_rows,
       (SELECT COUNT(*) FROM registrar_log
        WHERE  log_id > :g_start_log_id)                           AS test_log_rows,
       (SELECT status FROM students WHERE student_id = 1049)       AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)    AS max_115
FROM   dual;
