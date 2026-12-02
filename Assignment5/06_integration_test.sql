-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0 - Packages
-- Phase 5.1: Integration Test (13 pts)
-- Script : 06_integration_test.sql
-- Run as : HUSSINA (XEPDB1)
-- Author : Umutoni Hussina | ID: 28222
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- Record the current highest log ID for post-rollback verification.
VARIABLE v_start_log_id NUMBER
BEGIN
    SELECT NVL(MAX(log_id), 0)
    INTO :v_start_log_id
    FROM registrar_log;
END;
/

-- Prepare the required test conditions inside this transaction.
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

DECLARE
    v_message VARCHAR2(400);
    v_enrollment_id NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
    v_score_before NUMBER;
    v_score_after NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE('REGISTRAR MODULE 2.0 - INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('==============================================');

-- P1: Enroll student 1010 in course 103.
    DBMS_OUTPUT.PUT_LINE('P1: ENROLLMENT');
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND UPPER(status) = 'ACTIVE';

    DBMS_OUTPUT.PUT_LINE('P1 enrollment ID: ' || v_enrollment_id);

-- P2: Duplicate enrollment.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P2: DUPLICATE ENROLLMENT');
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

-- P3: 500-level course GPA rule.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P3: GPA TOO LOW');
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

-- P4: Suspended student.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P4: STUDENT NOT ACTIVE');
    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

-- P5: Course capacity rule.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P5: COURSE FULL');
    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

-- P6: Unknown course code.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P6: COURSE NOT FOUND');
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

-- P7: Test both seats_left overloads.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P7: OVERLOADED SEATS_LEFT');
    DBMS_OUTPUT.PUT_LINE('Course ID 103: ' || reg_util_pkg.seats_left(103));
    DBMS_OUTPUT.PUT_LINE('Course code CS202: ' || reg_util_pkg.seats_left('CS202'));

-- P8: Save 87.3; expected rounded score is 87.5 (B).
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P8: VALID SCORE');
    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

-- P9: Reject 105 and prove the stored score did not change.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P9: INVALID SCORE');
    SELECT score INTO v_score_before
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    SELECT score INTO v_score_after
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('Score before: ' ||
        NVL(TO_CHAR(v_score_before), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Score after: ' ||
        NVL(TO_CHAR(v_score_after), 'NULL'));

-- P10: Recalculate student 1010's GPA.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P10: GPA RECALCULATION');
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || TO_CHAR(v_old_gpa, '0.00'));
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || TO_CHAR(v_new_gpa, '0.00'));

-- P11: Tuition for students 1001 and 1010.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P11: TUITION');
    DBMS_OUTPUT.PUT_LINE('Student 1001: ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)));
    DBMS_OUTPUT.PUT_LINE('Student 1010: ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

-- P12: Session counters after the test calls.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P12: SESSION SUMMARY');
    registrar_pkg.print_session_summary;
END;
/

-- P13: Reset package counters and print the zero values.
BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P13: RESET SESSION');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- P14: Deliberately test that can_enroll is PRIVATE.
-- Then leave it commented out so this script can continue.
-- BEGIN
-- DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

-- P15: Roll back test DML and verify database restoration.
ROLLBACK;

PROMPT P15: DATABASE VERIFICATION AFTER ROLLBACK

SELECT COUNT(*) AS enrollment_count_after_rollback
FROM enrollments;

SELECT COUNT(*) AS test_log_rows_after_rollback
FROM registrar_log
WHERE log_id > :v_start_log_id;

SELECT student_id, status
FROM students
WHERE student_id = 1049;

SELECT course_id, max_students
FROM courses
WHERE course_id = 115;

BEGIN
    DBMS_OUTPUT.PUT_LINE('Session summary after ROLLBACK:');
    registrar_pkg.print_session_summary;
END;
/

-- P7 both seats_left calls return 14.
-- P8 Score saved: 87.5 (B).
-- P9 rejected; score remains unchanged.
-- P10 GPA 2.80 -> 3.05.
-- P11 RWF 2,100,000 and RWF 1,500,000.
-- P12 enrolled 1, rejected 5, scores saved 1, scores rejected 1,
-- GPA updates 1.
-- P13 all counters zero.
-- P15 enrollment count 75 and test log rows 0.
