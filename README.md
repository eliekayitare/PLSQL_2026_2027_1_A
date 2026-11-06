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