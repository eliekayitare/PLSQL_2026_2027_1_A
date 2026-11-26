
-- ===========================================
-- FILE : 06_integration_test.sql
-- Purpose : Integration testing of all packages
-- Tests : P1-P15
-- Author : Alaa Balhusn | ID: 28530
-- ===========================================

SET SERVEROUTPUT ON;

-- =================================
-- PHASE 5 - BASELINE VERIFICATION
-- =================================

-- 1. Check current enrollment count
SELECT COUNT(*) AS total_enrollments
FROM enrollments;

-- 2. Check whether student 1010 is already
-- enrolled in course 103
SELECT enrollment_id, student_id, course_id
FROM enrollments
WHERE student_id = 1010
AND course_id = 103;

-- 3. Check seats remaining in course 103
SELECT reg_util_pkg.seats_left(103) AS seats_left
FROM dual;

-- 4. Check seats remaining in CS202
SELECT reg_util_pkg.seats_left('CS202') AS seats_left
FROM dual;

-- 5. Check student 1049
SELECT student_id, status
FROM students
WHERE student_id = 1049;

-- 6. Check course 115
SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;



SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS enrolled_students,
       c.max_students - COUNT(e.enrollment_id) AS seats_left
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
   AND e.status = 'Active'
WHERE c.course_id IN (103, 110, 115)
GROUP BY c.course_id, c.course_code, c.max_students
ORDER BY c.course_id;


-- =====================================================
-- FILE : 06_integration_test.sql
-- Purpose : Integration testing of all four packages
-- Tests : P1 - P15
-- Author : [ALAA BALHUSN] | ID: [28530]
-- =====================================================

SET SERVEROUTPUT ON;

DECLARE
    v_message       VARCHAR2(4000);
    v_enrollment_id NUMBER;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
    v_seats_id      NUMBER;
    v_seats_code    NUMBER;
    v_tuition       NUMBER;
    v_old_score     NUMBER;
    v_old_grade     VARCHAR2(10);
    v_score         NUMBER;
    v_grade         VARCHAR2(10);
    v_enroll_count  NUMBER;
    v_log_count     NUMBER;
    v_final_count   NUMBER;
    v_final_logs    NUMBER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 5 - INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('======================================');

    -- Start with clean session counters
    registrar_pkg.reset_session;

    -- Record baseline values for rollback verification
    SELECT COUNT(*) INTO v_enroll_count
    FROM enrollments;

    SELECT COUNT(*) INTO v_log_count
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('Baseline enrollments: ' || v_enroll_count);
    DBMS_OUTPUT.PUT_LINE('Baseline log rows: ' || v_log_count);

    -- Prepare test conditions
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Test conditions prepared.');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------');

    -- P1: Successful enrollment using course ID
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);

    -- Find P1 enrollment ID dynamically
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
    AND course_id = 103;

    DBMS_OUTPUT.PUT_LINE(
        'P1 enrollment ID: ' || v_enrollment_id
    );

    -- P2: Already enrolled
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);

    -- P3: GPA too low for CS501
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);

    -- P4: Student not active
    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);

    -- P5: Course full
    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);

    -- P6: Course not found
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);

    -- P7: Seats left using both overloads
    v_seats_id := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE(
        'P7: Seats left by ID: ' || v_seats_id
    );

    DBMS_OUTPUT.PUT_LINE(
        'P7: Seats left by code: ' || v_seats_code
    );

    -- P8: Save score for P1 enrollment
    registrar_pkg.record_score(
        v_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);

    -- P9: Reject invalid score for enrollment 5
    SELECT score, grade
    INTO v_old_score, v_old_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(5, 105, v_message);

    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);

    SELECT score, grade
    INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE(
        'P9: Original score/grade: ' ||
        v_old_score || '/' || v_old_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'P9: Current score/grade: ' ||
        v_score || '/' || v_grade
    );

    -- P10: Recalculate GPA for student 1010
    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10: Old GPA: ' || v_old_gpa ||
        ' | New GPA: ' || v_new_gpa
    );

    -- P11: Tuition calculations
    DBMS_OUTPUT.PUT_LINE(
        'P11: Student 1001 tuition: RWF ' ||
        TO_CHAR(report_pkg.tuition_for_student(1001))
    );

    DBMS_OUTPUT.PUT_LINE(
        'P11: Student 1010 tuition: RWF ' ||
        TO_CHAR(report_pkg.tuition_for_student(1010))
    );

    -- P12: Print session summary
    DBMS_OUTPUT.PUT_LINE('--------------------------------------');
    DBMS_OUTPUT.PUT_LINE('P12: SESSION SUMMARY');

    registrar_pkg.print_session_summary;

    -- P14 is tested separately in the SQL worksheet.
     DECLARE
       v_result VARCHAR2(200);
     BEGIN
       v_result := registrar_pkg.can_enroll(1010, 103);
       DBMS_OUTPUT.PUT_LINE(v_result);
     END;
    /
    -- P15: Rollback the entire test transaction
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------');
    DBMS_OUTPUT.PUT_LINE('P15: TRANSACTION ROLLED BACK');

    SELECT COUNT(*) INTO v_final_count
    FROM enrollments;

    SELECT COUNT(*) INTO v_final_logs
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment count after rollback: ' || v_final_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Log count after rollback: ' || v_final_logs
    );

    DBMS_OUTPUT.PUT_LINE(
        'Original enrollment count: ' || v_enroll_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Original log count: ' || v_log_count
    );

    -- README question 3:
    -- Session counters are not transactional.
    -- Print summary after rollback, before reset.
    DBMS_OUTPUT.PUT_LINE('--------------------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'SESSION SUMMARY AFTER ROLLBACK'
    );

    registrar_pkg.print_session_summary;

    -- P13: Reset session and print summary
    DBMS_OUTPUT.PUT_LINE('--------------------------------------');
    DBMS_OUTPUT.PUT_LINE('P13: RESET SESSION');

    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('END OF INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('======================================');

END;
/

-- Final SQL verification after rollback

-- ======================================
-- FINAL DATABASE VERIFICATION
-- ======================================

SELECT COUNT(*) AS enrollments_after_rollback
FROM enrollments;

SELECT COUNT(*) AS log_rows_after_rollback
FROM registrar_log;

SELECT student_id, status
FROM students
WHERE student_id = 1049;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

-- =================================
-- END OF BASELINE VERIFICATION
-- =================================

