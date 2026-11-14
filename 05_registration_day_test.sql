-- ===========================================
-- SCRIPT : 05_registration_day_test.sql
-- Phase 4: Registration Day integration test
-- Rules  : R1 to R9 (the whole module runs in ONE transaction
--          and the script ends with ROLLBACK)
-- Author : IRAKOZE Nicole Promesse | ID: 29185
-- Run    : as a script (F5) so every statement shares one transaction
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SELECT COUNT(*) AS enrollments_before FROM enrollments;
SELECT COUNT(*) AS log_rows_before    FROM registrar_log;

SELECT student_id, status, gpa
FROM   students
WHERE  student_id IN (1001, 1010, 1049)
ORDER BY student_id;

SELECT c.course_id, c.course_code, c.max_students,
       (SELECT COUNT(*) FROM enrollments e
        WHERE  e.course_id = c.course_id AND e.status = 'Active') AS active_enrollments
FROM   courses c
WHERE  c.course_id = 115;
DECLARE
  v_msg VARCHAR2(200);
  v_enr enrollments.enrollment_id%TYPE;
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== STEP 1: test conditions ===');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  DBMS_OUTPUT.PUT_LINE('Student 1049 set to Suspended, rows updated: ' || SQL%ROWCOUNT);
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('Course 115 max_students set to 3, rows updated: ' || SQL%ROWCOUNT);
  DBMS_OUTPUT.PUT_LINE('=== STEP 2: enrollment requests ===');
  FOR r IN (SELECT 'T1' AS test, 1010 AS student_id, 103 AS course_id FROM dual
            UNION ALL SELECT 'T2', 1001, 101 FROM dual
            UNION ALL SELECT 'T3', 1016, 110 FROM dual
            UNION ALL SELECT 'T4', 1049, 104 FROM dual
            UNION ALL SELECT 'T5', 1020, 115 FROM dual
            UNION ALL SELECT 'T6', 9999, 101 FROM dual
            UNION ALL SELECT 'T7', 1030, 999 FROM dual)
  LOOP
    pr_enroll_student(r.student_id, r.course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE(r.test || ': ' || v_msg);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('=== STEP 3: scores ===');
  SELECT MAX(enrollment_id)
  INTO   v_enr
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;

  pr_record_score(v_enr, 87.3, v_msg);  DBMS_OUTPUT.PUT_LINE('T8:  ' || v_msg);
  pr_record_score(3,     91.2, v_msg);  DBMS_OUTPUT.PUT_LINE('T9:  ' || v_msg);
  pr_record_score(5,     105,  v_msg);  DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);
  pr_record_score(9999,  80,   v_msg);  DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);

  DBMS_OUTPUT.PUT_LINE('=== STEP 4: GPA ===');
  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T12: student 1001  ' || v_old || ' -> ' || v_new);
  pr_recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T13: student 1010  ' || v_old || ' -> ' || v_new);

  DBMS_OUTPUT.PUT_LINE('=== STEP 5: course report ===');
  pr_course_report('Computer Science');
END;
/

SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
GROUP BY action
ORDER BY action;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

SELECT status, COUNT(*) AS how_many
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
GROUP BY status;

ROLLBACK;

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS log_rows_after_rollback    FROM registrar_log;

SELECT student_id, status, gpa
FROM   students
WHERE  student_id IN (1001, 1010, 1049)
ORDER BY student_id;

SELECT course_id, max_students FROM courses WHERE course_id = 115;