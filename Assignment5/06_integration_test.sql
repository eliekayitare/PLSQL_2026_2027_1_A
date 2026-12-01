
-- ============================================================
-- AUCA REGISTRAR MODULE 2.0
-- ASSIGNMENT 5 - PHASE 5: INTEGRATION TESTS
-- Student: Gusenga Arnold
-- Student ID: 29820
-- Course: INSY 8311
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;

-- ============================================================
-- INITIAL SETUP
-- ============================================================

-- Reset package session counters before starting the tests.
BEGIN
    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('Initial session counters reset.');
END;
/

-- Prepare the required test conditions.
-- Student 1049 must be Suspended for P4.
-- Course 115 must have capacity 3 for P5.

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

-- Confirm test conditions.

SELECT student_id, first_name, last_name, status
FROM students
WHERE student_id = 1049;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

-- ============================================================
-- P1: SUCCESSFUL ENROLLMENT
-- Student 1010 enrolls in course 103 (CS202).
-- ============================================================

VARIABLE v_test_enrollment_id NUMBER;

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1010,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P1 RESULT: ' || v_message);

    -- Save the newly created enrollment ID for P8 and P9.
    SELECT MAX(enrollment_id)
    INTO :v_test_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';
END;
/

PRINT v_test_enrollment_id;

-- Verify P1 enrollment.

SELECT enrollment_id, student_id, course_id, status
FROM enrollments
WHERE enrollment_id = :v_test_enrollment_id;

-- ============================================================
-- P2: DUPLICATE ENROLLMENT
-- ============================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1010,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P2 RESULT: ' || v_message);
END;
/

-- ============================================================
-- P3: GPA TOO LOW
-- Student 1016 has GPA 2.7.
-- Course 110 is CS501, a 500-level course.
-- ============================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1016,
        p_course_id  => 110,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P3 RESULT: ' || v_message);
END;
/

-- ============================================================
-- P4: STUDENT NOT ACTIVE
-- Student 1049 is Suspended.
-- ============================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1049,
        p_course_id  => 104,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P4 RESULT: ' || v_message);
END;
/

-- ============================================================
-- P5: COURSE FULL
-- Course ENG101 has capacity 3.
-- ============================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1020,
        p_course_code => 'ENG101',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P5 RESULT: ' || v_message);
END;
/

-- ============================================================
-- P6: COURSE NOT FOUND
-- ============================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1030,
        p_course_code => 'XX999',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P6 RESULT: ' || v_message);
END;
/

-- ============================================================
-- P7: OVERLOADED SEATS_LEFT FUNCTIONS
-- Test NUMBER and VARCHAR2 versions.
-- ============================================================

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'P7 - Course ID 103: ' ||
        reg_util_pkg.seats_left(103)
    );

    DBMS_OUTPUT.PUT_LINE(
        'P7 - Course Code CS202: ' ||
        reg_util_pkg.seats_left('CS202')
    );
END;
/

-- ============================================================
-- P8: RECORD AND ROUND SCORE
-- Score 87.3 should become 87.5 (B).
-- ============================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => :v_test_enrollment_id,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8 RESULT: ' || v_message);
END;
/

-- ============================================================
-- P9: REJECT INVALID SCORE
-- Score 105 must be rejected.
-- ============================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => :v_test_enrollment_id,
        p_score         => 105,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P9 RESULT: ' || v_message);
END;
/

-- Verify the score remains valid after P9.

SELECT enrollment_id, score, grade
FROM enrollments
WHERE enrollment_id = :v_test_enrollment_id;

-- ============================================================
-- P10: RECALCULATE GPA
-- Jack's GPA should change from 2.80 to 3.50.
-- ============================================================

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        p_student_id => 1010,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('P10 OLD GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 NEW GPA: ' || v_new_gpa);
END;
/

-- ============================================================
-- P11: TUITION CALCULATIONS
-- ============================================================

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'P11 Alice Tuition: RWF ' ||
        TO_CHAR(report_pkg.tuition_for_student(1001), 'FM999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'P11 Jack Tuition: RWF ' ||
        TO_CHAR(report_pkg.tuition_for_student(1010), 'FM999,999,999')
    );
END;
/

-- ============================================================
-- P12: PRINT SESSION COUNTERS
-- Expected after the tests:
-- Enrolled: 1
-- Rejected: 5
-- Scores saved: 1
-- Scores rejected: 1
-- GPAs updated: 1
-- ============================================================

BEGIN
    registrar_pkg.print_session_summary;
END;
/

-- ============================================================
-- P13: RESET SESSION COUNTERS
-- ============================================================

BEGIN
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('P13: Session counters reset.');

    registrar_pkg.print_session_summary;
END;
/

-- ============================================================
-- P14: TEST PRIVATE PROCEDURE ACCESS
-- This statement is EXPECTED to produce PLS-00302.
-- can_enroll is private inside the package body.
-- ============================================================

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        registrar_pkg.can_enroll(1010, 103)
    );
END;
/

-- ============================================================
-- P15: TEST TRANSACTION ROLLBACK
-- No COMMIT is issued in this script.
-- ROLLBACK must undo the test data changes.
-- ============================================================


PROMPT ============================================
PROMPT P15: BEFORE ROLLBACK
PROMPT ============================================

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS total_logs
FROM registrar_log;

SELECT student_id, gpa, status
FROM students
WHERE student_id IN (1010, 1049);

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

-- Undo all uncommitted integration test changes.

ROLLBACK;

PROMPT
PROMPT ============================================
PROMPT P15: AFTER ROLLBACK
PROMPT ============================================

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS total_logs
FROM registrar_log;

SELECT student_id, gpa, status
FROM students
WHERE student_id IN (1010, 1049);

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

