-- ===========================================
-- Purpose : Intergration test
-- Author : MUGISHA INTWALI Prince | ID: 20253sen036
-- ===========================================
SET SERVEROUTPUT ON
DECLARE
    v_message       VARCHAR2(4000);
    v_enrollment_id ENROLLMENTS.ENROLLMENT_ID%TYPE;

    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;

    v_seats_id      NUMBER;
    v_seats_code    NUMBER;

    v_score_before ENROLLMENTS.SCORE%TYPE;
    v_score_after  ENROLLMENTS.SCORE%TYPE;

    v_tuition_1001 NUMBER;
    v_tuition_1010 NUMBER;

BEGIN

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('       REGISTRAR PACKAGE TESTS');
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- Start with zero session counters.
    registrar_pkg.reset_session;


    ------------------------------------------------
    -- P1: Successful enrollment
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P1: ENROLL STUDENT');

    registrar_pkg.enroll_student(
        1010,
        103,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('Actual: ' || v_message);

    -- Find the enrollment ID created by P1.
    SELECT MAX(ENROLLMENT_ID)
    INTO v_enrollment_id
    FROM ENROLLMENTS
    WHERE STUDENT_ID = 1010
      AND COURSE_ID = 103;

    DBMS_OUTPUT.PUT_LINE(
        'P1 Enrollment ID: ' || v_enrollment_id
    );


    ------------------------------------------------
    -- P2: Already enrolled
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P2: DUPLICATE ENROLLMENT');

    registrar_pkg.enroll_student(
        1001,
        'CS101',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('Actual: ' || v_message);


    ------------------------------------------------
    -- P3: GPA too low
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P3: GPA REQUIREMENT');

    registrar_pkg.enroll_student(
        1016,
        'CS501',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('Actual: ' || v_message);


    ------------------------------------------------
    -- P4: Student suspended
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P4: SUSPENDED STUDENT');

    registrar_pkg.enroll_student(
        1049,
        104,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('Actual: ' || v_message);


    ------------------------------------------------
    -- P5: Course full
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P5: COURSE FULL');

    registrar_pkg.enroll_student(
        1020,
        'ENG101',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('Actual: ' || v_message);


    ------------------------------------------------
    -- P6: Course not found
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P6: COURSE NOT FOUND');

    registrar_pkg.enroll_student(
        1030,
        'XX999',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('Actual: ' || v_message);


    ------------------------------------------------
    -- P7: Seats left
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P7: SEATS LEFT');

    v_seats_id := reg_util_pkg.seats_left(103);

    v_seats_code := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE(
        'Seats left for course 103: ' || v_seats_id
    );

    DBMS_OUTPUT.PUT_LINE(
        'Seats left for CS202: ' || v_seats_code
    );


    ------------------------------------------------
    -- P8: Save score
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P8: RECORD SCORE');

    registrar_pkg.record_score(
        v_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('Actual: ' || v_message);


    ------------------------------------------------
    -- P9: Invalid score
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P9: INVALID SCORE');

    SELECT SCORE
    INTO v_score_before
    FROM ENROLLMENTS
    WHERE ENROLLMENT_ID = 5;

    registrar_pkg.record_score(
        5,
        105,
        v_message
    );

    SELECT SCORE
    INTO v_score_after
    FROM ENROLLMENTS
    WHERE ENROLLMENT_ID = 5;

    DBMS_OUTPUT.PUT_LINE('Actual: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(
        'Score before: ' || NVL(TO_CHAR(v_score_before), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Score after: ' || NVL(TO_CHAR(v_score_after), 'NULL')
    );


    ------------------------------------------------
    -- P10: Recalculate GPA
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P10: RECALCULATE GPA');

    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Old GPA: ' || TO_CHAR(v_old_gpa, 'FM990D00')
    );

    DBMS_OUTPUT.PUT_LINE(
        'New GPA: ' || TO_CHAR(v_new_gpa, 'FM990D00')
    );


    ------------------------------------------------
    -- P11: Tuition functions
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P11: TUITION');

    v_tuition_1001 :=
        report_pkg.tuition_for_student(1001);

    v_tuition_1010 :=
        report_pkg.tuition_for_student(1010);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: ' ||
        reg_util_pkg.format_rwf(v_tuition_1001)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: ' ||
        reg_util_pkg.format_rwf(v_tuition_1010)
    );


    ------------------------------------------------
    -- P12: Print session summary
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P12: SESSION SUMMARY');

    registrar_pkg.print_session_summary;


    ------------------------------------------------
    -- P13: Reset and print summary
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'P13: RESET SESSION');

    registrar_pkg.reset_session;

    registrar_pkg.print_session_summary;


    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========================================');
    DBMS_OUTPUT.PUT_LINE('       TESTS P1-P13 COMPLETED');
    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/

--checking the can_enroll function
SET SERVEROUTPUT ON
DECLARE
    v_result VARCHAR2(100);
BEGIN
    v_result := registrar_pkg.can_enroll(1010, 103);
    DBMS_OUTPUT.PUT_LINE(v_result);
END;
/