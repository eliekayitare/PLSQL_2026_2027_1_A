NAMES:INEZA Hope
ID:20252SEN107

-- ASSIGNMENT 5 - PHASE 5
-- 06_integration_test.sql


SET SERVEROUTPUT ON


-- 1. CHECK EXPECTED BASELINE


DECLARE
    v_students NUMBER;
    v_enrollments NUMBER;
    v_student1049 NUMBER;
    v_duplicate NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_students
    FROM students
    WHERE student_id = 1049;

    SELECT COUNT(*) INTO v_enrollments
    FROM enrollments;

    SELECT COUNT(*) INTO v_duplicate
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    IF v_students = 0 THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Student 1049 is missing.');
    END IF;

    IF v_enrollments <> 75 THEN
        RAISE_APPLICATION_ERROR(-20002,
            'Expected 75 baseline enrollments.');
    END IF;

    IF v_duplicate > 0 THEN
        RAISE_APPLICATION_ERROR(-20003,
            'Student 1010 is already enrolled in course 103.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Baseline checks passed.');
END;
/



VARIABLE baseline_logs NUMBER

BEGIN
    SELECT COUNT(*) INTO :baseline_logs
    FROM registrar_log;
END;
/


-- 2. PREPARE TEST CONDITIONS


UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

PROMPT Test conditions prepared.


-- 3. RUN P1 - P11


DECLARE
    v_message VARCHAR2(400);
    v_enrollment_id NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
    v_seats NUMBER;
BEGIN

    -- P1: Successful enrollment

    DBMS_OUTPUT.PUT_LINE('--- P1 ---');

    registrar_pkg.enroll_student(
        1010, 103, v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);

    SELECT MAX(enrollment_id)
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    -- P2: Duplicate enrollment

    DBMS_OUTPUT.PUT_LINE('--- P2 ---');

    registrar_pkg.enroll_student(
        1001, 'CS101', v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P3: GPA too low for 500-level course

    DBMS_OUTPUT.PUT_LINE('P3 ');

    registrar_pkg.enroll_student(
        1016, 'CS501', v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P4: Student not active

    DBMS_OUTPUT.PUT_LINE('--- P4 ---');

    registrar_pkg.enroll_student(
        1049, 104, v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P5: Course full

    DBMS_OUTPUT.PUT_LINE('--- P5 ---');

    registrar_pkg.enroll_student(
        1020, 'ENG101', v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P6: Course not found

    DBMS_OUTPUT.PUT_LINE('--- P6 ---');

    registrar_pkg.enroll_student(
        1030, 'XX999', v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P7: Check seats left

    DBMS_OUTPUT.PUT_LINE('--- P7 ---');

    DBMS_OUTPUT.PUT_LINE(
        'Course 103 seats left: ' ||
        reg_util_pkg.seats_left(103)
    );

    DBMS_OUTPUT.PUT_LINE(
        'CS202 seats left: ' ||
        reg_util_pkg.seats_left('CS202')
    );

    -- P8: Record valid score

    DBMS_OUTPUT.PUT_LINE('--- P8 ---');

    registrar_pkg.record_score(
        v_enrollment_id, 87.3, v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P9: Reject invalid score

    DBMS_OUTPUT.PUT_LINE('--- P9 ---');

    registrar_pkg.record_score(
        5, 105, v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P10: Recalculate GPA

    DBMS_OUTPUT.PUT_LINE('--- P10 ---');

    registrar_pkg.recalculate_gpa(
        1010, v_old_gpa, v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Old GPA: ' || v_old_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'New GPA: ' || v_new_gpa
    );

    -- P11: Calculate tuition

    DBMS_OUTPUT.PUT_LINE('--- P11 ---');

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001 tuition: ' ||
        reg_util_pkg.format_rwf(
            report_pkg.tuition_for_student(1001)
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010 tuition: ' ||
        reg_util_pkg.format_rwf(
            report_pkg.tuition_for_student(1010)
        )
    );

END;
/


-- 4. P12: SESSION SUMMARY


PROMPT
PROMPT ===== P12: SESSION SUMMARY =====

BEGIN
    registrar_pkg.print_session_summary;
END;
/


-- 5. P15: ROLLBACK AND VERIFY




ROLLBACK;

DECLARE
    v_enrollments NUMBER;
    v_logs NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_enrollments
    FROM enrollments;

    SELECT COUNT(*) INTO v_logs
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments after rollback: ' || v_enrollments
    );

    DBMS_OUTPUT.PUT_LINE(
        'Logs after rollback: ' || v_logs
    );

    IF v_enrollments = 75
       AND v_logs = :baseline_logs THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS: Database restored successfully.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'CHECK: Baseline does not match expected values.'
        );
    END IF;
END;
/


-- 6. P13: RESET SESSION COUNTERS



BEGIN
    registrar_pkg.print_session_summary;

    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE(
        'Session counters reset.'
    );

    registrar_pkg.print_session_summary;
END;
/


-- 7. P14: PRIVATE PROCEDURE TEST

-- EXEC registrar_pkg.can_enroll(1010, 103);
