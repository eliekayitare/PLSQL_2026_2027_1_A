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

SELECT
    fn_can_enroll(1010, 103) AS ENROLLMENT_RESULT
FROM DUAL;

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
        p_student_id => 1001,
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

Registration Day Integration Test results

____________________________________
     REGISTRATION DAY TEST
____________________________________
STEP 1: Test conditions prepared.

STEP 2: ENROLLMENT REQUESTS
Student 1010, Course 103: Enrolled: Jack Anderson in CS202
Student 1001, Course 101: Rejected: ALREADY ENROLLED
Student 1016, Course 110: Rejected: GPA TOO LOW
Student 1049, Course 104: Rejected: STUDENT NOT ACTIVE
Student 1020, Course 115: Rejected: COURSE FULL
Student 9999, Course 101: Rejected: STUDENT NOT FOUND
Student 1030, Course 999: Rejected: COURSE NOT FOUND

STEP 3: RECORD SCORES
T8: Score saved: 87.3 (B)
T9: Score saved: 91.2 (A)
T10: Rejected: Score must be between 0 and 100.
T11: Rejected: Enrollment ID does not exist.

STEP 4: GPA RECALCULATION
Student 1001:  3.48 ->  3.52
Student 1010:  2.80 ->  3.04

STEP 5: COURSE REPORT
______________________________________
          COURSE REPORT
______________________________________
Department: Computer Science
--------------------------------------
Course: CS101 - Introduction to Programming
Instructor: Dr. Johnson
Seats left: 25
Number graded: 10
Average score: 81.98
Grades: A=1, B=6, C=3, D=0, F=0
--------------------------------------
Course: CS201 - Database Management Systems
Instructor: Dr. Smith
Seats left: 21
Number graded: 9
Average score: 87.22
Grades: A=4, B=4, C=1, D=0, F=0
--------------------------------------
Course: CS202 - PL/SQL Programming
Instructor: Dr. 
Brown
Seats left: 14
Number graded: 10
Average score: 86.7
Grades: A=3, B=6, C=1, D=0, F=0
--------------------------------------
Course: CS301 - Data Structures
Instructor: Dr. 
Wilson
Seats left: 24
Number graded: 6
Average score: 84.25
Grades: A=1, B=4, C=1, D=0, F=0
--------------------------------------
Course: CS302 - Web Development
Instructor: Dr. Davis
Seats left: 29
Number graded: 6
Average score: 86.08
Grades: A=3, B=2, C=1, D=0, F=0
--------------------------------------
Course: CS401 - Algorithms
Instructor: Dr. Miller
Seats left: 21
Number graded: 4
Average score: 83.63
Grades: A=1, B=2, C=1, D=0, F=0
--------------------------------------
Course: CS402 - Software Engineering
Instructor: Dr. 
Garcia
Seats left: 26
Number graded: 3
Average score: 80.5
Grades: A=0, B=2, C=1, D=0, F=0
--------------------------------------
Course: CS403 - Computer Networks
Instructor: Dr. 
Martinez
Seats left: 24
Number graded: 4
Average score: 85.25
Grades: A=1, B=2, C=1, D=0, F=0
--------------------------------------
Course: CS404 - Operating Systems
Instructor: Dr. 
Anderson
Seats left: 27
Number graded: 2
Average score: 76.75
Grades: A=0, B=1, C=1, D=0, F=0
--------------------------------------
Course: CS501 - Machine Learning
Instructor: Dr. 
Thomas
Seats left: 18
Number graded: 2
Average score: 93.75
Grades: A=2, B=0, C=0, D=0, F=0
______________________________________
          DEPARTMENT TOTAL
______________________________________
Total courses: 10
Total graded: 56
Overall average: 84.85
Grade distribution: A=16, B=29, C=11, D=0, F=0
_____________________________________________

STEP 6: LOG VERIFICATION
ENROLL: 2
ENROLL_REJECTED: 8
GPA_UPDATE: 3
SCORE: 3
SCORE_REJECTED: 2

DATABASE OBJECT STATUS
FUNCTION - FN_CAN_ENROLL - VALID
FUNCTION - FN_LETTER_GRADE - VALID
FUNCTION - FN_SEATS_LEFT - VALID
FUNCTION - FN_STUDENT_AVERAGE - VALID
FUNCTION - FN_STUDENT_NAME - VALID
PROCEDURE - PR_COURSE_REPORT - VALID
PROCEDURE - PR_ENROLL_STUDENT - VALID
PROCEDURE - PR_LOG_ACTION - VALID
PROCEDURE - PR_RECALCULATE_ALL_GPAS - VALID
PROCEDURE - PR_RECALCULATE_GPA - VALID
PROCEDURE - PR_RECORD_SCORE - VALID
PROCEDURE - PR_ROUND_SCORE - VALID

STEP 7: ROLLBACK COMPLETED.
