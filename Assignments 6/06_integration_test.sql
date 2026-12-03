 File: 06_integration_test.sql
-- Phase 5.1: Single-transaction integration test (P1-P15)
-- ============================================================================
Author:murisa Francine
ID:20252SEN235
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_msg         VARCHAR2(400);
    v_old_gpa     NUMBER;
    v_new_gpa     NUMBER;
    v_enr_id_p1   enrollments.enrollment_id%TYPE;
    v_enr_cnt     NUMBER;
    v_log_cnt     NUMBER;
BEGIN
    -- Prepare test conditions in current transaction
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    -- P1: Enroll 1010 in 103
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_msg);

    -- P2: Duplicate enrollment 1001 in CS101
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_msg);

    -- P3: Low GPA for 500-level CS501
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_msg);

    -- P4: Student 1049 not active
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_msg);

    -- P5: Course ENG101 full
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_msg);

    -- P6: Course code not found
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_msg);

    -- P7: seats_left by ID and by code
    DBMS_OUTPUT.PUT_LINE(
        'P7: seats_left(103)=' || reg_util_pkg.seats_left(103) ||
        ', seats_left(''CS202'')=' || reg_util_pkg.seats_left('CS202')
    );

    -- P8: Record score 87.3 on P1 enrollment (looked up via SQL)
    SELECT enrollment_id
    INTO v_enr_id_p1
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    registrar_pkg.record_score(v_enr_id_p1, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8: ' || v_msg);

    -- P9: Invalid score 105 on enrollment 5
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_msg);

    -- P10: Recalculate GPA for 1010
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(
        'P10: ' || TO_CHAR(v_old_gpa, 'FM9.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM9.00')
    );

    -- P11: Tuition for 1001 and 1010
    DBMS_OUTPUT.PUT_LINE(
        'P11: 1001=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) ||
        ', 1010=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010))
    );

    -- P12: Print session summary
    DBMS_OUTPUT.PUT_LINE('--- P12: Session Summary ---');
    registrar_pkg.print_session_summary;

    -- P13: Reset session then print summary
    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('--- P13: After reset_session ---');
    registrar_pkg.print_session_summary;

    -- Rollback all test DML changes
    ROLLBACK;

    -- P15: Verify state after ROLLBACK
    SELECT COUNT(*) INTO v_enr_cnt FROM enrollments;
    SELECT COUNT(*) INTO v_log_cnt FROM registrar_log;
    DBMS_OUTPUT.PUT_LINE('P15: ENROLLMENTS count = ' || v_enr_cnt || ', REGISTRAR_LOG count = ' || v_log_cnt);
END;
/

-- P14 test (run once for PLS-00302 screenshot, then comment out before final run):
 DECLARE
    v_res VARCHAR2(50);
 BEGIN
    v_res := registrar_pkg.can_enroll(1010, 103);
END;
 /

