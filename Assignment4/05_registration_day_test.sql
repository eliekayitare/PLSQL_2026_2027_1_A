-- PHASE 4: registration day integration test
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
v_msg     VARCHAR2(200);
v_enr_id  enrollments.enrollment_id%TYPE;
v_old_gpa students.gpa%TYPE;
v_new_gpa students.gpa%TYPE;
BEGIN
-- Step 1: test conditions
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3    WHERE course_id  = 115;
DBMS_OUTPUT.PUT_LINE('Step 1: student 1049 suspended, course 115 limited to 3 seats');
-- Step 2: the seven enrollment requests (T1-T7)
DBMS_OUTPUT.PUT_LINE('Step 2: enrollment requests');
FOR r IN (SELECT 1 AS test_no, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
SELECT 2, 1001, 101 FROM dual UNION ALL
SELECT 3, 1016, 110 FROM dual UNION ALL
SELECT 4, 1049, 104 FROM dual UNION ALL
SELECT 5, 1020, 115 FROM dual UNION ALL
SELECT 6, 9999, 101 FROM dual UNION ALL
SELECT 7, 1030, 999 FROM dual ORDER BY 1)
LOOP
pr_enroll_student(r.student_id, r.course_id, v_msg);
DBMS_OUTPUT.PUT_LINE('  T' || r.test_no || ' (' || r.student_id || ' in ' || r.course_id || '): ' || v_msg);
END LOOP;
-- Step 3: scores (T8-T11); the enrollment_id of the new enrollment is found with SQL
DBMS_OUTPUT.PUT_LINE('Step 3: scores');
SELECT enrollment_id INTO v_enr_id FROM enrollments WHERE student_id = 1010 AND course_id = 103;
pr_record_score(v_enr_id, 87.3, v_msg);  DBMS_OUTPUT.PUT_LINE('  T8 : ' || v_msg);
pr_record_score(3,        91.2, v_msg);  DBMS_OUTPUT.PUT_LINE('  T9 : ' || v_msg);
pr_record_score(5,        105,  v_msg);  DBMS_OUTPUT.PUT_LINE('  T10: ' || v_msg);
pr_record_score(9999,     80,   v_msg);  DBMS_OUTPUT.PUT_LINE('  T11: ' || v_msg);
-- Step 4: GPA (T12, T13)
DBMS_OUTPUT.PUT_LINE('Step 4: GPA');
pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
DBMS_OUTPUT.PUT_LINE('  T12 (1001): ' || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
DBMS_OUTPUT.PUT_LINE('  T13 (1010): ' || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
-- Step 5: report
DBMS_OUTPUT.PUT_LINE('Step 5: report');
pr_course_report('Computer Science');
END;
/
-- Step 6: verification (still inside the same, uncommitted transaction)
-- T14: log rows for this run
SELECT action, COUNT(*) AS log_rows FROM registrar_log GROUP BY action ORDER BY action;
SELECT object_name, object_type, status FROM   user_objects WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER BY object_type, object_name;
-- Step 7: clean up (T15)
ROLLBACK;
SELECT COUNT(*) AS enrollment_rows FROM enrollments;     
SELECT COUNT(*) AS registrar_log_rows FROM registrar_log; 
SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, max_students FROM courses WHERE course_id = 115;


