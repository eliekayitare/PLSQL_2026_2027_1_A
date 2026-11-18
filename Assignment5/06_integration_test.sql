-- ===========================================
-- SCRIPT : 06_integration_test.sql
-- Purpose: Test registrar and report packages
-- Author : Mutangana Joseph | ID: 29061
-- ===========================================

SET SERVEROUTPUT ON;

-- Reset session counters before testing
BEGIN
    registrar_pkg.reset_session;
END;
/

-- Prepare test conditions
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

-- ===========================================
-- P1 - P7: ENROLLMENT TESTS
-- ===========================================

DECLARE
    v_message VARCHAR2(200);
    v_seats_1 NUMBER;
    v_seats_2 NUMBER;

BEGIN

    -- P1: Successful enrollment
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);

    -- P2: Student already enrolled
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);

    -- P3: GPA too low for 500-level course
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);

    -- P4: Student is suspended
    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);

    -- P5: Course is full
    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);

    -- P6: Course does not exist
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);

    -- P7: Check seats remaining
    v_seats_1 := reg_util_pkg.seats_left(103);
    v_seats_2 := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE('P7: Course 103 seats left = ' || v_seats_1);
    DBMS_OUTPUT.PUT_LINE('P7: CS202 seats left = ' || v_seats_2);

END;
/

-- ===========================================
-- P8 - P10: SCORE AND GPA TESTS
-- ===========================================

DECLARE
    v_enrollment_id NUMBER;
    v_message VARCHAR2(200);
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;

BEGIN

    -- Find the enrollment created in P1
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';

    -- P8: Save score 87.3
    registrar_pkg.record_score(
        v_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);

    -- P9: Attempt invalid score 105
    registrar_pkg.record_score(
        5,
        105,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);

    -- P10: Recalculate GPA
    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10: GPA changed from '
        || v_old_gpa
        || ' to '
        || v_new_gpa
    );

END;
/

-- ===========================================
-- P11: TUITION TESTS
-- ===========================================

BEGIN

    DBMS_OUTPUT.PUT_LINE(
        'P11: Student 1001 Tuition = '
        || reg_util_pkg.format_rwf(
            report_pkg.tuition_for_student(1001)
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'P11: Student 1010 Tuition = '
        || reg_util_pkg.format_rwf(
            report_pkg.tuition_for_student(1010)
        )
    );

END;
/

-- ===========================================
-- P12 - P14: SESSION AND ACCESS TESTS
-- ===========================================

-- P12: Print session summary
BEGIN
    DBMS_OUTPUT.PUT_LINE('P12: SESSION SUMMARY');
    registrar_pkg.print_session_summary;
END;
/

-- P13: Reset session counters
BEGIN
    DBMS_OUTPUT.PUT_LINE('P13: AFTER RESET');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- P14: Test access to private function
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        registrar_pkg.can_enroll(1010, 103)
    );
END;
/

-- ===========================================
-- P15: ROLLBACK TEST
-- ===========================================

ROLLBACK;

-- Print session summary after rollback
BEGIN
    DBMS_OUTPUT.PUT_LINE('P15: SESSION SUMMARY AFTER ROLLBACK');
    registrar_pkg.print_session_summary;
END;
/

-- Verify enrollment count
SELECT COUNT(*) AS enrollment_count
FROM enrollments;

-- Verify log count
SELECT COUNT(*) AS log_count
FROM registrar_log;