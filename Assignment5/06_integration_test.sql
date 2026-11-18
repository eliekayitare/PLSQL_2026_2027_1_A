-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5 (Project): Registrar Module 2.0 - Packages
-- Phase 5.1 : Integration test (13 pts)
-- Script    : 06_integration_test.sql
-- Run as    : lecturer (XEPDB1), after scripts 01_ to 05_
-- Author    : Cedrick Rukundo | ID: 27946
-- ============================================================
-- The data changes of the whole script are ONE transaction:
-- Step 1 prepares the test conditions, Steps 2 to 6 run the tests,
-- Step 7 does the ROLLBACK, Step 8 proves that the tables are back
-- to their start state. Run the script in ONE go (F5).
--
-- Package variables (the session counters) are NOT part of the
-- transaction, so the ROLLBACK does not change them (README question 3).
--
-- Test P14 (calling a private routine) raises a compile error on
-- purpose. It is written as a comment so that the script runs without
-- error. To take the screenshot: remove the comment marks of that block,
-- run the block alone, take the screenshot, then comment it out again.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ------------------------------------------------------------
-- Step 0: state BEFORE the test
-- (expected: 75 enrollments, active status for 1049, max 35 for 115,
--  GPA 2.8 for 1010)
-- ------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM enrollments)    AS enrollments_before,
       (SELECT COUNT(*) FROM registrar_log)  AS log_rows_before,
       (SELECT status FROM students WHERE student_id = 1049)      AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)   AS max_students_115,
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
-- Step 2: Enrollment tests P1 to P6
-- The first call of registrar_pkg in this session also runs its
-- initialization section: look for 'registrar_pkg loaded for ...'
-- ------------------------------------------------------------
DECLARE
    v_message VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('Step 2 | ENROLLMENT TESTS');

    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('P1 | enroll_student(1010, 103)      | ' || v_message);

    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE('P2 | enroll_student(1001, ''CS101'')  | ' || v_message);

    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE('P3 | enroll_student(1016, ''CS501'')  | ' || v_message);

    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('P4 | enroll_student(1049, 104)      | ' || v_message);

    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE('P5 | enroll_student(1020, ''ENG101'') | ' || v_message);

    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE('P6 | enroll_student(1030, ''XX999'')  | ' || v_message);
END;
/


-- ------------------------------------------------------------
-- Step 3: P7 - seats_left by ID and by code (both must give 14)
-- (a SELECT: this also proves the functions work inside SQL)
-- ------------------------------------------------------------
SELECT reg_util_pkg.seats_left(103)      AS seats_by_id_103,
       reg_util_pkg.seats_left('CS202')  AS seats_by_code_cs202
FROM   dual;


-- ------------------------------------------------------------
-- Step 4: Score tests P8 to P10
-- The ID of the new enrollment of student 1010 in course 103 is
-- found with SQL (it is not typed).
-- ------------------------------------------------------------
DECLARE
    v_message       VARCHAR2(200);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_score_before  enrollments.score%TYPE;
    v_score_after   enrollments.score%TYPE;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Step 4 | SCORE AND GPA TESTS');

    SELECT enrollment_id
    INTO   v_enrollment_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id  = 103;

    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('P8  | record_score(P1 enrollment ' || v_enrollment_id
                         || ', 87.3) | ' || v_message);

    -- P9: the score of enrollment 5 must stay unchanged
    SELECT score INTO v_score_before FROM enrollments WHERE enrollment_id = 5;
    registrar_pkg.record_score(5, 105, v_message);
    SELECT score INTO v_score_after  FROM enrollments WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('P9  | record_score(5, 105) | ' || v_message
                         || ' (stored score before = ' || v_score_before
                         || ', after = ' || v_score_after || ')');

    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 | recalculate_gpa(1010) | '
                         || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> '
                         || TO_CHAR(v_new_gpa, 'FM0.00'));
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Step 4 stopped: a needed enrollment was not found '
                             || '(did P1 enroll student 1010 in course 103?)');
END;
/


-- ------------------------------------------------------------
-- Step 5: P11 - tuition (1001: RWF 2,100,000 and 1010: RWF 1,500,000)
-- ------------------------------------------------------------
SELECT reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) AS tuition_1001,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)) AS tuition_1010
FROM   dual;


-- ------------------------------------------------------------
-- Step 6: P12 - session summary, and the log rows of this run
-- (expected: Enrolled 1, Rejected 5, Scores saved 1,
--  Scores rejected 1, GPA updates 1)
-- ------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('Step 6 | P12 - SESSION SUMMARY BEFORE THE ROLLBACK');
    registrar_pkg.print_session_summary;
END;
/

SELECT action, COUNT(*) AS log_rows
FROM   registrar_log
GROUP BY action
ORDER BY action;

-- ------------------------------------------------------------
-- P14: a private routine cannot be called from outside the package.
-- Expected: PLS-00302: component 'CAN_ENROLL' must be declared.
-- (Commented out so the script runs without error; remove the
--  comment marks to take the screenshot, then comment it out again.)
-- ------------------------------------------------------------
-- DECLARE
--     v_result VARCHAR2(30);
-- BEGIN
--     v_result := registrar_pkg.can_enroll(1010, 103);
--     DBMS_OUTPUT.PUT_LINE(v_result);
-- END;
-- /


-- ------------------------------------------------------------
-- Step 7: ROLLBACK (undoes Steps 1 to 6 in the tables)
-- ------------------------------------------------------------
ROLLBACK;

-- README question 3: the summary AFTER the ROLLBACK, before reset_session.
-- The counters are package variables, not table data, so they keep
-- the values of P12.
BEGIN
    DBMS_OUTPUT.PUT_LINE('Step 7 | SESSION SUMMARY AFTER THE ROLLBACK (before reset_session)');
    registrar_pkg.print_session_summary;
END;
/

-- P13: reset_session, then print_session_summary (all counters 0)
BEGIN
    DBMS_OUTPUT.PUT_LINE('Step 7 | P13 - AFTER reset_session');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/


-- ------------------------------------------------------------
-- Step 8: P15 - proof that the database is back to its start state
-- ------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM enrollments)    AS enrollments_after,
       (SELECT COUNT(*) FROM registrar_log)  AS log_rows_after,
       (SELECT status FROM students WHERE student_id = 1049)      AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)   AS max_students_115,
       (SELECT gpa FROM students WHERE student_id = 1010)         AS gpa_1010
FROM   dual;
