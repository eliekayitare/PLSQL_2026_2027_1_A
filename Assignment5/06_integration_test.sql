-- ============================================================
-- 06_integration_test.sql (Phase 5.1: Integration Test)
-- AUCA Course: INSY 8311
--AUCA Course: INSY 8311
-- NAMES: INEMA MARIE MERVEILLE | ID: 29137
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- SINGLE-TRANSACTION INTEGRATION TEST (P1 THROUGH P15)
-- ============================================================

DECLARE
    v_msg        VARCHAR2(200);
    v_p1_enr_id  enrollments.enrollment_id%TYPE;
    v_old_gpa    NUMBER;
    v_new_gpa    NUMBER;
    v_seats_id   NUMBER;
    v_seats_code NUMBER;
    v_count      NUMBER;
    v_course_id  courses.course_id%TYPE;

BEGIN
    -- Reset package session counters
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('REGISTRAR MODULE 2.0 INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('====================================');

    -- --------------------------------------------------------
    -- PREPARE TEST CONDITIONS
    -- --------------------------------------------------------

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Test student 1049 does not exist.');
    END IF;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20002,
            'Test course 115 does not exist.');
    END IF;

    -- Confirm course 115 is ENG101
    SELECT COUNT(*)
    INTO v_count
    FROM courses
    WHERE course_id = 115
      AND course_code = 'ENG101';

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20003,
            'Course 115 is not ENG101. Check the test data.');
    END IF;

    -- --------------------------------------------------------
    -- P1: ENROLL BY COURSE ID
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1  : ' || v_msg);

    -- --------------------------------------------------------
    -- P2: DUPLICATE ENROLLMENT (RULE R2)
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2  : ' || v_msg);

    -- --------------------------------------------------------
    -- P3: 500-LEVEL GPA REQUIREMENT (RULE R4)
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3  : ' || v_msg);

    -- --------------------------------------------------------
    -- P4: NON-ACTIVE STUDENT (RULE R1)
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4  : ' || v_msg);

    -- --------------------------------------------------------
    -- P5: FULL COURSE (RULE R3)
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5  : ' || v_msg);

    -- --------------------------------------------------------
    -- P6: NON-EXISTENT COURSE CODE
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6  : ' || v_msg);

    -- --------------------------------------------------------
    -- P7: OVERLOADED SEATS_LEFT (BY ID AND BY CODE)
    -- --------------------------------------------------------

    v_seats_id   := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE(
        'P7  : seats_left(103)=' || v_seats_id ||
        ', seats_left(''CS202'')=' || v_seats_code
    );

    -- --------------------------------------------------------
    -- P8: FIND P1 ENROLLMENT VIA SQL AND RECORD SCORE 87.3
    -- --------------------------------------------------------

    SELECT enrollment_id
    INTO v_p1_enr_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    registrar_pkg.record_score(v_p1_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8  : ' || v_msg);

    -- --------------------------------------------------------
    -- P9: OUT-OF-RANGE SCORE REJECTED (RULE R5)
    -- --------------------------------------------------------

    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9  : ' || v_msg);

    -- --------------------------------------------------------
    -- P10: RECALCULATE GPA FOR STUDENT 1010 (RULE R7)
    -- --------------------------------------------------------

    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(
        'P10 : ' || TO_CHAR(v_old_gpa, 'FM0.00') ||
        ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00')
    );

    -- --------------------------------------------------------
    -- P11: TUITION FOR STUDENTS 1001 AND 1010 (RULE R10)
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(
        'P11 : 1001=' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) ||
        ', 1010=' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010))
    );

    -- --------------------------------------------------------
    -- P12: PRINT SESSION SUMMARY BEFORE RESET
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('P12 :');
    registrar_pkg.print_session_summary;

    -- --------------------------------------------------------
    -- P13: RESET SESSION COUNTERS AND PRINT AGAIN
    -- --------------------------------------------------------

    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('P13 :');
    registrar_pkg.print_session_summary;

    -- --------------------------------------------------------
    -- P14: PRIVATE ROUTINE ACCESS CHECK
    -- Uncomment briefly to capture PLS-00302 screenshot, then
    -- comment out so the script runs cleanly:
    -- v_msg := registrar_pkg.can_enroll(1010, 103);
    -- --------------------------------------------------------

END;
/

-- ============================================================
-- P15: ROLLBACK TEST TRANSACTION AND VERIFY CLEAN STATE
-- ============================================================

ROLLBACK;

SELECT
    COUNT(*) AS enrollments_after_rollback
FROM enrollments;

SELECT
    COUNT(*) AS test_rows_in_log
FROM registrar_log;

-- Verify session counters persist after ROLLBACK (README Q3)
BEGIN
    registrar_pkg.print_session_summary;
END;
/
