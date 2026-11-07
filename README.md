1. testing the fn_letter_grade function

SELECT fn_letter_grade(95) AS GRADE FROM DUAL;
SELECT fn_letter_grade(85) AS GRADE FROM DUAL;
SELECT fn_letter_grade(75) AS GRADE FROM DUAL;
SELECT fn_letter_grade(65) AS GRADE FROM DUAL;
SELECT fn_letter_grade(45) AS GRADE FROM DUAL;

2. TESTing the fn_student_name function

SELECT fn_student_name(1001) AS name FROM DUAL;

3. Testing the seat function

SELECT
    COURSE_ID,
    COURSE_NAME,
    fn_seats_left(COURSE_ID) AS SEATS_LEFT
FROM COURSES;

4. Testing the corse average function

SELECT
    S.STUDENT_ID,
    S.FIRST_NAME || ' ' || S.LAST_NAME AS STUDENT_NAME,
    fn_student_average(S.STUDENT_ID) AS STUDENT_AVERAGE
FROM STUDENTS S;

5. TESTING the fn_can_enroll function

SET SERVEROUTPUT ON;

DECLARE
    v_result BOOLEAN;
BEGIN
    v_result := fn_can_enroll(1001, 110);

    IF v_result THEN
        DBMS_OUTPUT.PUT_LINE('Student can enroll.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Student cannot enroll.');
    END IF;
END;
/

Procedures

1. testing the registrar log procedure

inserting in one entry
===
BEGIN
    pr_log_action(
        p_action     => 'ENROLL',
        p_student_id => 1,
        p_course_id  => 101,
        p_details    => 'Student successfully enrolled'
    );
END;
/

testing to see if it works
===
Select * from registrar_log;

testing defualt values
===
BEGIN
    pr_log_action(
        p_action     => 'GPA_UPDATE',
        p_student_id => 1
    );
END;
/

2. testing the rounding procedure

SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before rounding: ' || v_score);

    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('After rounding: ' || v_score);
END;
/

3. testing the enrollment procedure

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    pr_enroll_student(
        p_student_id => 1,
        p_course_id  => 101,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

checking the loging table for enrollment
SELECT *
FROM REGISTRAR_LOG
ORDER BY LOG_ID DESC;

4. testing the recored score procedure

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    pr_record_score(
        p_enrollment_id => 1,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

5. testing the recalculate gpa procedure

SET SERVEROUTPUT ON;

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || NVL(TO_CHAR(v_old_gpa), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || NVL(TO_CHAR(v_new_gpa), 'NULL'));
END;
/

batch processing

1. testing the recalcualte gpa all procedure

SET SERVEROUTPUT ON;

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN

    -- TEST 1: Default minimum (1 graded course)
    pr_recalculate_all_gpas(
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('--- TEST 1: DEFAULT ---');
    DBMS_OUTPUT.PUT_LINE('GPAs changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs unchanged: ' || v_unchanged);

    -- Restore the original database state before test 2
    ROLLBACK;

    -- TEST 2: Minimum of 3 graded courses
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed    => v_changed,
        p_unchanged  => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('--- TEST 2: MINIMUM 3 ---');
    DBMS_OUTPUT.PUT_LINE('GPAs changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs unchanged: ' || v_unchanged);

    -- Undo test changes
    ROLLBACK;

END;
/

2. testing the course report procedure

Default parameter (all departments)
===
BEGIN
    pr_course_report;
END;
/

SET SERVEROUTPUT ON;

Positional notation
===
BEGIN
    pr_course_report('Computer Science');
END;
/

Named notation
===
BEGIN
    pr_course_report(
        p_department => 'English'
    );
END;
/