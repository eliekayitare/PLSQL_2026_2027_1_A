--------------------------------------------------------------------------------
-- Script: 06_integration_test.sql
-- Purpose: Single-transaction integration test (P1-P15) ending in ROLLBACK
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

-- Prepare test state inside the single transaction ending with ROLLBACK
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3 WHERE course_id = 115;

DECLARE
    v_msg      VARCHAR2(400);
    v_old_gpa  NUMBER;
    v_new_gpa  NUMBER;
    v_enr_1010 NUMBER;
    v_seats_id NUMBER;
    v_seats_cd NUMBER;
BEGIN
    -- P1: Enroll 1010 in 103
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_msg);

    -- P2: Enroll 1001 in CS101
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_msg);

    -- P3: Enroll 1016 in CS501
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_msg);

    -- P4: Enroll 1049 in 104
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_msg);

    -- P5: Enroll 1020 in ENG101
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_msg);

    -- P6: Enroll 1030 in XX999
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_msg);

    -- P7: seats_left(103) and seats_left('CS202')
    v_seats_id := reg_util_pkg.seats_left(103);
    v_seats_cd := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('P7: seats_left(103)=' || v_seats_id || ', seats_left(CS202)=' || v_seats_cd);

    -- P8: Score 87.3 for enrollment created in P1
    SELECT enrollment_id
    INTO v_enr_1010
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    registrar_pkg.record_score(v_enr_1010, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8: ' || v_msg);

    -- P9: Score 105 for enrollment 5
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_msg);

    -- P10: Recalculate GPA of 1010
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10: ' || TO_CHAR(v_old_gpa, '0.00') || ' -> ' || TO_CHAR(v_new_gpa, '0.00'));

    -- P11: Tuition for 1001 and 1010
    DBMS_OUTPUT.PUT_LINE(
        'P11: 1001=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
        || ', 1010=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010))
    );

    -- P12: Print session summary
    DBMS_OUTPUT.PUT_LINE('--- P12 Session Summary ---');
    registrar_pkg.print_session_summary;

    -- P13: Reset session and print summary again
    DBMS_OUTPUT.PUT_LINE('--- P13 After reset_session ---');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;

    -- P14: Uncomment first to capture PLS-00302 screenshot, then comment back out
    -- v_msg := registrar_pkg.can_enroll(1010, 103);
END;
/

-- P15: Roll back all test changes and verify row counts
ROLLBACK;

SELECT COUNT(*) AS enrollment_count FROM enrollments;
SELECT COUNT(*) AS log_row_count FROM registrar_log;