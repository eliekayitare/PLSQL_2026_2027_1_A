/*
SCRIPT  : 06_integration_test.sql
Purpose : Phase 5.1 - End-to-end integration tests P1-P15 and ROLLBACK check
Author  : Eric Kayihura  ID: 29719
*/
SET SERVEROUTPUT ON;

-- Reset session counters and capture pre-test baseline counts
EXEC registrar_pkg.reset_session;

SELECT COUNT(*) AS pre_test_enrollments FROM enrollments;
SELECT COUNT(*) AS pre_test_logs FROM registrar_log;

-- Main integration test transaction (P1 - P13)
DECLARE
    v_msg         VARCHAR2(200);
    v_old_gpa     NUMBER;
    v_new_gpa     NUMBER;
    v_p1_enr_id   enrollments.enrollment_id%TYPE;
    v_score_before enrollments.score%TYPE;
    v_score_after  enrollments.score%TYPE;
BEGIN
    -- Prepare test conditions within the same transaction
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id = 115;

    -- P1: Valid enrollment by course ID
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1  : ' || v_msg);

    -- P2: Duplicate enrollment by course code
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2  : ' || v_msg);

    -- P3: 500-level course with GPA below 3.0
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3  : ' || v_msg);

    -- P4: Inactive/Suspended student
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4  : ' || v_msg);

    -- P5: Course full (ENG101 / course 115)
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5  : ' || v_msg);

    -- P6: Non-existent course code
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6  : ' || v_msg);

    -- P7: Overloaded seats_left by ID and by code
    DBMS_OUTPUT.PUT_LINE('P7  : seats_left(103)=' || reg_util_pkg.seats_left(103) ||
                         ', seats_left(''CS202'')=' || reg_util_pkg.seats_left('CS202'));

    -- P8: Record score on P1 enrollment (find ID dynamically via SQL)
    SELECT enrollment_id
    INTO v_p1_enr_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id  = 103;

    registrar_pkg.record_score(v_p1_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8  : ' || v_msg);

    -- P9: Out-of-range score (105) on enrollment 5
    SELECT score INTO v_score_before FROM enrollments WHERE enrollment_id = 5;
    registrar_pkg.record_score(5, 105, v_msg);
    SELECT score INTO v_score_after FROM enrollments WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('P9  : ' || v_msg || ' (Before=' || v_score_before || ', After=' || v_score_after || ')');

    -- P10: Recalculate GPA for student 1010
    registrar_pkg.recalculate_gpa(1010, v_msg, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 : ' || v_msg || ' (' || TO_CHAR(v_old_gpa, 'FM0.00') ||
                         ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00') || ')');

    -- P11: Tuition calculation via report_pkg
    DBMS_OUTPUT.PUT_LINE('P11 : 1001=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) ||
                         ', 1010=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    -- P12: Print session summary before reset
    DBMS_OUTPUT.PUT_LINE('P12 :');
    registrar_pkg.print_session_summary;

    -- P13: Reset session counters and print summary
    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('P13 :');
    registrar_pkg.print_session_summary;
END;
/

/*
-- P14: Uncomment briefly to capture PLS-00302 screenshot, then keep commented out
DECLARE
    v_res VARCHAR2(50);
BEGIN
    v_res := registrar_pkg.can_enroll(1010, 103);
END;
/
*/

-- P15: Roll back all test DML changes and verify database restoration
ROLLBACK;

SELECT COUNT(*) AS post_rollback_enrollments FROM enrollments;
SELECT COUNT(*) AS post_rollback_logs FROM registrar_log;