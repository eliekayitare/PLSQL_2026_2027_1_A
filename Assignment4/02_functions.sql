-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), NULL when score is NULL
-- Rules   : R6
-- Author  : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================

CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER) RETURN VARCHAR2  IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    ELSIF p_score >= 90 THEN
        RETURN 'A';
    ELSIF p_score >= 80 THEN 
RETURN 'B';
    ELSIF p_score >= 70 THEN
        RETURN 'C';ELSIF p_score >= 60 THEN
        RETURN 'D';
    ELSE
        RETURN 'F';
    END IF;
END fn_letter_grade;
/
-- TEST FOR FUNCTION 1
SELECT fn_letter_grade(95) AS GRADE_A, 
    fn_letter_grade(85) AS GRADE_B, 
     fn_letter_grade(75) AS GRADE_C,  
         fn_letter_grade(65) AS GRADE_D, 
        fn_letter_grade(45) AS GRADE_F FROM DUAL;

        -- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Retrieves a student's full name
-- Params  : p_student_id IN STUDENTS.STUDENT_ID%TYPE
-- Returns : VARCHAR2 (full name or Unknown student)
-- Rules   : Supports R8 logging-related identification
-- Author  : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN STUDENTS.STUDENT_ID%TYPE)
RETURN VARCHAR2 IS
    v_student_name VARCHAR2(200);
BEGIN
    SELECT FIRST_NAME || ' ' || LAST_NAME
    INTO v_student_name FROM STUDENTS WHERE STUDENT_ID = p_student_id;
    RETURN v_student_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/
-- TEST FOR FUNCTION 2
 SELECT  STUDENT_ID, fn_student_name(STUDENT_ID) AS FULL_NAME FROM STUDENTS; 
 --Also test for a non existing student
 SELECT fn_student_name(999999) AS FULL_NAME FROM DUAL;
 -- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates available course seats
-- Params  : p_course_id IN COURSES.COURSE_ID%TYPE
-- Returns : NUMBER (available seats or NULL)
-- Rules   : R3
-- Author  : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left ( p_course_id IN COURSES.COURSE_ID%TYPE)
RETURN NUMBER IS
 v_seats_left NUMBER;
BEGIN
    SELECT c.MAX_STUDENTS -(SELECT COUNT(*)   FROM ENROLLMENTS e WHERE e.COURSE_ID = c.COURSE_ID AND e.STATUS = 'Active'  ) 
        INTO v_seats_left
            FROM COURSES c WHERE c.COURSE_ID = p_course_id;
       RETURN v_seats_left;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/
TEST FOR FUNCTION 3
SELECT COURSE_CODE, COURSE_NAME, MAX_STUDENTS,  fn_seats_left(COURSE_ID) AS SEATS_LEFT  FROM COURSES; 
-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates a student's average graded score
-- Params  : p_student_id IN STUDENTS.STUDENT_ID%TYPE
-- Returns : NUMBER (average rounded to 2 decimals)
-- Rules   : R7
-- Author  : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN STUDENTS.STUDENT_ID%TYPE)
RETURN NUMBER IS v_average NUMBER;
BEGIN
    SELECT ROUND(AVG(SCORE), 2) INTO v_average FROM ENROLLMENTS
    WHERE STUDENT_ID = p_student_id AND SCORE IS NOT NULL;
    RETURN v_average;
END fn_student_average;
/
TEST FOR FUNCTION 4
SELECT STUDENT_ID, FIRST_NAME, LAST_NAME, fn_student_average(STUDENT_ID) AS AVERAGE_SCORE
FROM STUDENTS;

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll in a course
-- Params  : p_student_id IN STUDENTS.STUDENT_ID%TYPE
--           p_course_id IN COURSES.COURSE_ID%TYPE
-- Returns : VARCHAR2 (OK or first failing rule)
-- Rules   : R1, R2, R3, R4
-- Author  : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN STUDENTS.STUDENT_ID%TYPE,
    p_course_id IN COURSES.COURSE_ID%TYPE)
RETURN VARCHAR2  IS
    v_student_status STUDENTS.STATUS%TYPE;
    v_student_gpa STUDENTS.GPA%TYPE;
    v_course_code COURSES.COURSE_CODE%TYPE;
    v_seats_left NUMBER;
BEGIN
    -- Check 1: Student exists
    BEGIN
     SELECT STATUS, GPA INTO v_student_status, v_student_gpa FROM STUDENTS
        WHERE STUDENT_ID = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;
    -- Check 2: Student is Active
    IF v_student_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;
    -- Check 3: Course exists
    BEGIN
        SELECT COURSE_CODE INTO v_course_code FROM COURSES  WHERE COURSE_ID = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;
    -- Check 4: Student is not already enrolled
    DECLARE
        v_existing NUMBER;
    BEGIN
        SELECT COUNT(*)  INTO v_existing FROM ENROLLMENTS WHERE STUDENT_ID = p_student_id  AND COURSE_ID = p_course_id;
        IF v_existing > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;
    END;
/
    -- Check 5: Course has available seats
    v_seats_left := fn_seats_left(p_course_id);
    IF v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;
    -- Check 6: 500-level courses require GPA >= 3.0
    IF SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1) = '5'
       AND NVL(v_student_gpa, 0) < 3.0  THEN
        RETURN 'GPA TOO LOW';
    END IF;
    -- All conditions passed
    RETURN 'OK';
END fn_can_enroll;
/
