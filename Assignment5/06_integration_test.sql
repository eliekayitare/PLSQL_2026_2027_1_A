
SET SERVEROUTPUT ON;
SET LINESIZE 200;

PROMPT ==========================================
PROMPT INTEGRATION TEST - INITIAL STATE
PROMPT ==========================================

SELECT COUNT(*) AS INITIAL_ENROLLMENTS
FROM enrollments;

SELECT COUNT(*) AS INITIAL_LOG_ROWS
FROM registrar_log;

SELECT student_id, first_name, last_name, status, gpa
FROM students
WHERE student_id IN (1010, 1016, 1049)
ORDER BY student_id;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;


PROMPT ==========================================
PROMPT PREPARING INTEGRATION TEST
PROMPT ==========================================

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;


PROMPT ==========================================
PROMPT P1 - SUCCESSFUL ENROLLMENT
PROMPT ==========================================

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1010,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);
END;
/


PROMPT ==========================================
PROMPT P2 - DUPLICATE ENROLLMENT
PROMPT ==========================================

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1001,
        p_course_code => 'CS101',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);
END;
/


PROMPT ==========================================
PROMPT P3 - GPA TOO LOW
PROMPT ==========================================

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1016,
        p_course_code => 'CS501',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);
END;
/


PROMPT ==========================================
PROMPT P4 - STUDENT NOT ACTIVE
PROMPT ==========================================

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1049,
        p_course_id  => 104,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);
END;
/


PROMPT ==========================================
PROMPT P5 - COURSE FULL
PROMPT ==========================================

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1020,
        p_course_code => 'ENG101',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);
END;
/


PROMPT ==========================================
PROMPT P6 - COURSE NOT FOUND
PROMPT ==========================================

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1030,
        p_course_code => 'XX999',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);
END;
/


PROMPT ==========================================
PROMPT P1 ENROLLMENT ID
PROMPT ==========================================

SELECT enrollment_id, student_id, course_id, status
FROM enrollments
WHERE student_id = 1010
  AND course_id = 103
ORDER BY enrollment_id DESC
FETCH FIRST 1 ROW ONLY;


PROMPT ==========================================
PROMPT P7 - CHECK AVAILABLE SEATS
PROMPT ==========================================

SELECT
    reg_util_pkg.seats_left(103) AS SEATS_BY_ID,
    reg_util_pkg.seats_left('CS202') AS SEATS_BY_CODE
FROM dual;


PROMPT ==========================================
PROMPT P8 - RECORD VALID SCORE
PROMPT ==========================================

DECLARE
    v_message VARCHAR2(300);
    v_enrollment_id enrollments.enrollment_id%TYPE;
BEGIN
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM (
        SELECT enrollment_id
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = 103
          AND status = 'Active'
        ORDER BY enrollment_id DESC
    )
    WHERE ROWNUM = 1;

    registrar_pkg.record_score(
        p_enrollment_id => v_enrollment_id,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);
END;
/


PROMPT ==========================================
PROMPT P9 - REJECT INVALID SCORE
PROMPT ==========================================

DECLARE
    v_message VARCHAR2(300);
    v_old_score enrollments.score%TYPE;
    v_new_score enrollments.score%TYPE;
BEGIN
    SELECT score
    INTO v_old_score
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(
        p_enrollment_id => 5,
        p_score         => 105,
        p_message       => v_message
    );

    SELECT score
    INTO v_new_score
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(
        'Score before: ' ||
        NVL(TO_CHAR(v_old_score), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Score after: ' ||
        NVL(TO_CHAR(v_new_score), 'NULL')
    );
END;
/


PROMPT ==========================================
PROMPT P10 - RECALCULATE JACK'S GPA
PROMPT ==========================================

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        p_student_id => 1010,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10: Jack GPA changed from ' ||
        TO_CHAR(v_old_gpa, '0.00') ||
        ' to ' ||
        TO_CHAR(v_new_gpa, '0.00')
    );
END;
/


PROMPT ==========================================
PROMPT P11 - TUITION CALCULATIONS
PROMPT ==========================================

SELECT
    1001 AS STUDENT_ID,
    reg_util_pkg.format_rwf(
        report_pkg.tuition_for_student(1001)
    ) AS TUITION
FROM dual

UNION ALL

SELECT
    1010,
    reg_util_pkg.format_rwf(
        report_pkg.tuition_for_student(1010)
    )
FROM dual;


PROMPT ==========================================
PROMPT P12 - SESSION SUMMARY
PROMPT ==========================================

BEGIN
    registrar_pkg.print_session_summary;
END;
/


PROMPT ==========================================
PROMPT P13 - RESET SESSION COUNTERS
PROMPT ==========================================

BEGIN
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/


PROMPT ==========================================
PROMPT P14 - PRIVATE FUNCTION ACCESS TEST
PROMPT ==========================================

PROMPT Tested separately in a SQL Worksheet.
PROMPT Expected error:
PROMPT PLS-00302: component 'CAN_ENROLL' must be declared.
PROMPT This confirms CAN_ENROLL is private.


PROMPT ==========================================
PROMPT P15 - ROLLBACK AND VERIFY FINAL STATE
PROMPT ==========================================

ROLLBACK;

PROMPT --- Verify enrollment count ---

SELECT COUNT(*) AS TOTAL_ENROLLMENTS
FROM enrollments;

PROMPT --- Verify registrar log count ---

SELECT COUNT(*) AS TOTAL_LOGS
FROM registrar_log;

PROMPT --- Verify student 1010 ---

SELECT student_id, first_name, last_name, status, gpa
FROM students
WHERE student_id = 1010;

PROMPT --- Verify student 1049 ---

SELECT student_id, first_name, last_name, status, gpa
FROM students
WHERE student_id = 1049;

PROMPT --- Verify course 115 ---

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

PROMPT ==========================================
PROMPT INTEGRATION TEST COMPLETED
PROMPT ==========================================
