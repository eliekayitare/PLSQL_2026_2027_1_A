-- =====================================================================
-- INSY 8311 - Assignment 4 : AUCA Registrar Module
-- Script  : 05_registration_day_test.sql   (Phase 4 - integration test)
-- Author  : Umubyeyi Alida | ID: 26459
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- highest log_id that existed before the test, used to isolate this run
VARIABLE g_start_log NUMBER

DECLARE
   v_msg           VARCHAR2(400);
   v_enr_id        enrollments.enrollment_id%TYPE;
   v_old_gpa       students.gpa%TYPE;
   v_new_gpa       students.gpa%TYPE;
   v_test_no       PLS_INTEGER := 0;

   -- the seven enrollment requests of Registration Day
   CURSOR c_requests IS
      SELECT 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
      SELECT 1001, 101 FROM dual UNION ALL
      SELECT 1016, 110 FROM dual UNION ALL
      SELECT 1049, 104 FROM dual UNION ALL
      SELECT 1020, 115 FROM dual UNION ALL
      SELECT 9999, 101 FROM dual UNION ALL
      SELECT 1030, 999 FROM dual;

   PROCEDURE show (p_label IN VARCHAR2, p_text IN VARCHAR2) IS
   BEGIN
      v_test_no := v_test_no + 1;
      DBMS_OUTPUT.PUT_LINE('T' || RPAD(v_test_no, 3) || RPAD(p_label, 32) || p_text);
   END show;
BEGIN
   SELECT NVL(MAX(log_id), 0) INTO :g_start_log FROM registrar_log;

   DBMS_OUTPUT.PUT_LINE('===== AUCA REGISTRATION DAY TEST - '
                        || TO_CHAR(SYSDATE, 'DD-MON-YYYY HH24:MI:SS') || ' =====');

   -- Step 1 : test conditions -----------------------------------------
   UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
   UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
   DBMS_OUTPUT.PUT_LINE('Step 1: student 1049 suspended, course 115 capacity set to 3');

   -- Step 2 : enrollment requests -------------------------------------
   DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Step 2: enrollment requests');
   FOR r IN c_requests LOOP
      pr_enroll_student(r.student_id, r.course_id, v_msg);
      show('Enroll ' || r.student_id || ' in ' || r.course_id, v_msg);
   END LOOP;

   -- Step 3 : scores ---------------------------------------------------
   DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Step 3: scores');

   SELECT enrollment_id
   INTO   v_enr_id
   FROM   enrollments
   WHERE  student_id = 1010
   AND    course_id  = 103;

   pr_record_score(v_enr_id, 87.3, v_msg);
   show('Score 87.3 for 1010 in 103 (#' || v_enr_id || ')', v_msg);

   pr_record_score(3, 91.2, v_msg);
   show('Score 91.2 for enrollment 3', v_msg);

   pr_record_score(5, 105, v_msg);
   show('Score 105 for enrollment 5', v_msg);

   pr_record_score(9999, 80, v_msg);
   show('Score 80 for enrollment 9999', v_msg);

   -- Step 4 : GPA ------------------------------------------------------
   DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Step 4: GPA recalculation');

   pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
   show('Recalculate GPA of 1001',
        TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

   pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
   show('Recalculate GPA of 1010',
        TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

   -- Step 5 : report ---------------------------------------------------
   DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Step 5: course report');
   pr_course_report('Computer Science');
END;
/

-- Step 6 : verification (same transaction, nothing committed yet) ------
PROMPT
PROMPT Step 6a: log rows per action for this run (T14)
SELECT action, COUNT(*) AS row_count
FROM   registrar_log
WHERE  log_id > :g_start_log
GROUP  BY action
ORDER  BY action;

PROMPT Step 6b: full log of this run
SELECT log_id, action, student_id, course_id, details, logged_by,
       TO_CHAR(logged_at, 'YYYY-MM-DD HH24:MI:SS') AS logged_at
FROM   registrar_log
WHERE  log_id > :g_start_log
ORDER  BY log_id;

PROMPT Step 6c: status of the module objects
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;

-- Step 7 : clean up ------------------------------------------------------
ROLLBACK;

PROMPT Step 7: after ROLLBACK (T15)
SELECT (SELECT COUNT(*) FROM enrollments)                                AS enrollments_rows,
       (SELECT COUNT(*) FROM registrar_log WHERE log_id > :g_start_log)  AS test_log_rows,
       (SELECT status FROM students WHERE student_id = 1049)             AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)          AS max_115,
       (SELECT gpa FROM students WHERE student_id = 1001)                AS gpa_1001
FROM   dual;