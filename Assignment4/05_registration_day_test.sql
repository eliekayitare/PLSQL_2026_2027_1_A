
SET SERVEROUTPUT ON;

DECLARE
v_message VARCHAR2(400);
v_enrollment_id enrollments.enrollment_id%TYPE;
 v_old_gpa students.gpa%TYPE;
 v_new_gpa students.gpa%TYPE;
v_start_log_id registrar_log.log_id%TYPE;
 v_count NUMBER;

BEGIN
SELECT NVL(MAX(log_id), 0)
INTO v_start_log_id
FROM registrar_log;
DBMS_OUTPUT.PUT_LINE('======================================');
DBMS_OUTPUT.PUT_LINE('PHASE 4: REGISTRATION DAY TEST');
 DBMS_OUTPUT.PUT_LINE('======================================');
 -- STEP 1: TEST CONDITIONS
 UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;
 UPDATE courses
 SET max_students = 3
 WHERE course_id = 115;
 DBMS_OUTPUT.PUT_LINE('STEP 1: Test conditions completed.');
 -- STEP 2: ENROLLMENT REQUESTS
 DBMS_OUTPUT.PUT_LINE(' ');
 DBMS_OUTPUT.PUT_LINE('STEP 2: ENROLLMENT REQUESTS');
    FOR r IN (
 SELECT 1010 student_id, 103 course_id FROM dual
UNION ALL
SELECT 1001, 101 FROM dual
UNION ALL
SELECT 1016, 110 FROM dual
UNION ALL
SELECT 1049, 104 FROM dual
UNION ALL
SELECT 1020, 115 FROM dual
UNION ALL
SELECT 9999, 101 FROM dual
UNION ALL
SELECT 1030, 999 FROM dual
)
 LOOP
 pr_enroll_student(
 r.student_id,
r.course_id,
v_message
 );

DBMS_OUTPUT.PUT_LINE(v_message);
END LOOP;
 -- STEP 3: SCORE TESTS
 DBMS_OUTPUT.PUT_LINE(' ');
 DBMS_OUTPUT.PUT_LINE('STEP 3: SCORE TESTS');
 SELECT enrollment_id
INTO v_enrollment_id
FROM enrollments
WHERE student_id = 1010
 AND course_id = 103
 AND status = 'Active';
pr_record_score(
 v_enrollment_id,
 87.3,
v_message
    );
 DBMS_OUTPUT.PUT_LINE(v_message);
 pr_record_score(3, 91.2, v_message);
DBMS_OUTPUT.PUT_LINE(v_message);
pr_record_score(5, 105, v_message);
DBMS_OUTPUT.PUT_LINE(v_message);
pr_record_score(9999, 80, v_message);
DBMS_OUTPUT.PUT_LINE(v_message);
 -- STEP 4: GPA RECALCULATION
 DBMS_OUTPUT.PUT_LINE(' ');
 DBMS_OUTPUT.PUT_LINE('STEP 4: GPA RECALCULATION');
pr_recalculate_gpa(
 1001,
v_old_gpa,
v_new_gpa
);
DBMS_OUTPUT.PUT_LINE(
 'Student 1001: ' ||
 v_old_gpa || ' -> ' || v_new_gpa
 );
 pr_recalculate_gpa(
1010,
v_old_gpa,
v_new_gpa
 );
 DBMS_OUTPUT.PUT_LINE(
'Student 1010: ' ||
v_old_gpa || ' -> ' || v_new_gpa
);
-- STEP 5: COURSE REPORT
 DBMS_OUTPUT.PUT_LINE(' ');
 DBMS_OUTPUT.PUT_LINE('STEP 5: COURSE REPORT');
pr_course_report('Computer Science');
 -- STEP 6: VERIFICATION
 DBMS_OUTPUT.PUT_LINE(' ');
DBMS_OUTPUT.PUT_LINE('STEP 6: LOG VERIFICATION');
    FOR r IN (
SELECT action, COUNT(*) total
FROM registrar_log
WHERE log_id > v_start_log_id
GROUP BY action
ORDER BY action
)
    LOOP
 DBMS_OUTPUT.PUT_LINE(
r.action || ': ' || r.total
        );
END LOOP;
 DBMS_OUTPUT.PUT_LINE(' ');
 DBMS_OUTPUT.PUT_LINE('OBJECT VALIDITY');

    FOR r IN (
SELECT object_name, object_type, status
FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
AND object_name IN (
'FN_LETTER_GRADE',
'FN_STUDENT_NAME',
'FN_SEATS_LEFT',
'FN_STUDENT_AVERAGE',
 'FN_CAN_ENROLL',
 'PR_LOG_ACTION',
'PR_ROUND_SCORE',
'PR_ENROLL_STUDENT',
'PR_RECORD_SCORE',
'PR_RECALCULATE_GPA',
'PR_RECALCULATE_ALL_GPAS',
'PR_COURSE_REPORT'
     )
 ORDER BY object_type, object_name
 )
 LOOP
DBMS_OUTPUT.PUT_LINE(
 r.object_type || ' ' ||
r.object_name || ': ' ||
r.status
 );
END LOOP;
-- STEP 7: CLEAN UP
ROLLBACK;
END;
/
-- FINAL VERIFICATION

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS remaining_test_logs
FROM registrar_log
WHERE log_id > (
    SELECT NVL(MAX(log_id), 0)
    FROM registrar_log
);


-- 1. Check student 1049
SELECT student_id, status
FROM students
WHERE student_id = 1049;

-- 2. Check course 115
SELECT course_id, max_students
FROM courses
WHERE course_id = 115;

-- 3. Check total enrollments
SELECT COUNT(*) AS total_enrollments
FROM enrollments;

-- 4. Check registrar logs
SELECT COUNT(*) AS total_logs
FROM registrar_log;


SELECT action, COUNT(*) AS total
FROM registrar_log
GROUP BY action
ORDER BY action;