-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4 (Project): The AUCA Registrar Module
-- Phase 4 : Registration Day Integration Test (20 pts)
-- Script  : 05_registration_day_test.sql
-- Run as  : lecturer (XEPDB1), after scripts 01_ to 04_
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- The whole script is ONE transaction: it changes data in
-- Steps 1 to 5, shows the results in Step 6, and ends with
-- ROLLBACK in Step 7, so it can be run again and again with
-- the same results. Run it in ONE go (F5), do not run parts.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED


-- ------------------------------------------------------------
-- Step 0: state BEFORE the test (expected: 75, 0, Active, 35)
-- ------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM enrollments)    AS enrollments_before,
       (SELECT COUNT(*) FROM registrar_log)  AS log_rows_before,
       (SELECT status FROM students WHERE student_id = 1049)      AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)   AS max_students_115,
       (SELECT gpa FROM students WHERE student_id = 1001)         AS gpa_1001,
       (SELECT gpa FROM students WHERE student_id = 1010)         AS gpa_1010
FROM   dual;


-- ------------------------------------------------------------
-- Step 1: Test conditions
-- Student 1049 becomes 'Suspended'; course 115 gets max_students = 3
-- ------------------------------------------------------------
BEGIN
    UPDATE students
    SET    status = 'Suspended'
    WHERE  student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('Step 1 | student 1049 set to Suspended (rows: ' || SQL%ROWCOUNT || ')');

    UPDATE courses
    SET    max_students = 3
    WHERE  course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Step 1 | course 115 set to max_students = 3 (rows: ' || SQL%ROWCOUNT || ')');
END;
/


-- ------------------------------------------------------------
-- Step 2: The seven enrollment requests (T1 to T7)
-- A cursor FOR loop over a query that lists the requests
-- calls pr_enroll_student for each one.
-- ------------------------------------------------------------
DECLARE
    v_message VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('Step 2 | ENROLLMENT REQUESTS');
    FOR r IN (SELECT test_id, student_id, course_id
              FROM  (SELECT 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual
                     UNION ALL SELECT 'T2', 1001, 101 FROM dual
                     UNION ALL SELECT 'T3', 1016, 110 FROM dual
                     UNION ALL SELECT 'T4', 1049, 104 FROM dual
                     UNION ALL SELECT 'T5', 1020, 115 FROM dual
                     UNION ALL SELECT 'T6', 9999, 101 FROM dual
                     UNION ALL SELECT 'T7', 1030, 999 FROM dual)
              ORDER BY test_id) LOOP

        pr_enroll_student(r.student_id, r.course_id, v_message);

        DBMS_OUTPUT.PUT_LINE(r.test_id || ' | Enroll ' || r.student_id
                             || ' in ' || r.course_id || ' | ' || v_message);
    END LOOP;
END;
/


-- ------------------------------------------------------------
-- Step 3: Scores (T8 to T11)
-- The ID of the new enrollment of student 1010 in course 103 is
-- found with SQL (it is not typed).
-- ------------------------------------------------------------
DECLARE
    v_message       VARCHAR2(200);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_score_before  enrollments.score%TYPE;
    v_score_after   enrollments.score%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Step 3 | SCORES');

    SELECT enrollment_id
    INTO   v_enrollment_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id  = 103;

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('T8  | Score 87.3 for 1010 in 103 | ' || v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('T9  | Score 91.2 for enrollment 3 | ' || v_message);

    -- T10: the score of enrollment 5 must stay unchanged
    SELECT score INTO v_score_before FROM enrollments WHERE enrollment_id = 5;
    pr_record_score(5, 105, v_message);
    SELECT score INTO v_score_after  FROM enrollments WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('T10 | Score 105 for enrollment 5 | ' || v_message
                         || ' (stored score before = ' || v_score_before
                         || ', after = ' || v_score_after || ')');

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('T11 | Score 80 for enrollment 9999 | ' || v_message);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Step 3 stopped: a needed enrollment was not found '
                             || '(did Step 2 enroll student 1010 in course 103?)');
END;
/


-- ------------------------------------------------------------
-- Step 4: GPA of students 1001 and 1010 (T12 and T13)
-- ------------------------------------------------------------
DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Step 4 | GPA RECALCULATION');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12 | Recalculate GPA of 1001 | '
                         || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> '
                         || TO_CHAR(v_new_gpa, 'FM0.00'));

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13 | Recalculate GPA of 1010 | '
                         || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> '
                         || TO_CHAR(v_new_gpa, 'FM0.00'));
END;
/


-- ------------------------------------------------------------
-- Step 5: Report of the Computer Science department
-- ------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('Step 5 | COURSE REPORT');
    pr_course_report('Computer Science');
END;
/


-- ------------------------------------------------------------
-- Step 6: Verification (SQL recap) - still inside the transaction
-- ------------------------------------------------------------

-- 6a: number of log rows per action for this run (T14)
SELECT action, COUNT(*) AS log_rows
FROM   registrar_log
GROUP BY action
ORDER BY action;

-- 6b: all functions and procedures of the module must be VALID
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND   (object_name LIKE 'FN\_%' ESCAPE '\'
    OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER BY object_type, object_name;

SELECT COUNT(*)                                          AS module_objects,
       SUM(CASE WHEN status = 'VALID' THEN 1 ELSE 0 END) AS valid_objects
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND   (object_name LIKE 'FN\_%' ESCAPE '\'
    OR object_name LIKE 'PR\_%' ESCAPE '\');


-- ------------------------------------------------------------
-- Step 7: Clean up (T15)
-- ROLLBACK undoes everything done by this script; the SELECT
-- afterwards proves that the database is back to its start state.
-- ------------------------------------------------------------
ROLLBACK;

SELECT (SELECT COUNT(*) FROM enrollments)    AS enrollments_after,
       (SELECT COUNT(*) FROM registrar_log)  AS log_rows_after,
       (SELECT status FROM students WHERE student_id = 1049)      AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)   AS max_students_115,
       (SELECT gpa FROM students WHERE student_id = 1001)         AS gpa_1001,
       (SELECT gpa FROM students WHERE student_id = 1010)         AS gpa_1010
FROM   dual;
