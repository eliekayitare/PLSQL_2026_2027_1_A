-- Phase 1: Helper Functions (20 pts)

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : CYOMORO RUZIGANA KENNY | ID: 29323
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (p_score NUMBER) 
RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    ELSIF p_score >= 90 THEN
        RETURN 'A';
    ELSIF p_score >= 80 THEN
        RETURN 'B';
    ELSIF p_score >= 70 THEN
        RETURN 'C';
    ELSIF p_score >= 60 THEN
        RETURN 'D';
    ELSE
        RETURN 'F';
    END IF;
END;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns the full name of a student
-- Params : p_student_id IN NUMBER
-- Returns : VARCHAR2 (first and last name), or 'Unknown student' if not found
-- Rules : None
-- Author : CYOMORO RUZIGANA KENNY | ID: 29323
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (p_student_id NUMBER) 
RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name 
    INTO v_name
    FROM students 
    WHERE student_id = p_student_id;
    
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : calculates available seats in a course
-- Params : p_course_id IN NUMBER
-- Returns : NUMBER, or NULL if the course does not exist
-- Rules : R3
-- Author : CYOMORO RUZIGANA KENNY | ID: 29323
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id NUMBER) 
RETURN NUMBER IS
    v_max NUMBER;
    v_enrolled NUMBER;
BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    
    SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = p_course_id AND status = 'Active';
    
    RETURN v_max - v_enrolled;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : calculates the average score of a student
-- Params : p_student_id IN NUMBER
-- Returns : NUMBER rounded to 2 decimals, or NULL if no scores exist
-- Rules : None
-- Author : CYOMORO RUZIGANA KENNY | ID: 29323
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (p_student_id NUMBER) 
RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) 
    INTO v_avg
    FROM enrollments 
    WHERE student_id = p_student_id AND score IS NOT NULL;
    
    RETURN v_avg;
END;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks if a student is eligible to enroll in a course
-- Params : p_student_id IN NUMBER, p_course_id IN NUMBER
-- Returns : VARCHAR2 ('OK' or the first failing rule message)
-- Rules : R1, R2, R3, R4
-- Author : CYOMORO RUZIGANA KENNY | ID: 29323
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (p_student_id NUMBER, p_course_id NUMBER) 
RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_already_enrolled NUMBER;
    v_seats NUMBER;
BEGIN
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status != 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;


    BEGIN
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RETURN 'COURSE NOT FOUND';
    END;

    -- Check R2 (Already enrolled)
    SELECT COUNT(*) INTO v_already_enrolled FROM enrollments WHERE student_id = p_student_id AND course_id = p_course_id;
    IF v_already_enrolled > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    v_seats := fn_seats_left(p_course_id);
    IF v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    IF SUBSTR(v_course_code, 3, 1) = '5' AND v_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/

SELECT 
    s.student_id,
    fn_student_name(s.student_id) AS student_name,
    fn_student_average(s.student_id) AS avg_score,
    c.course_id,
    c.course_code,
    fn_seats_left(c.course_id) AS seats_available,
    fn_can_enroll(s.student_id, c.course_id) AS enroll_status,
    fn_letter_grade(85) AS test_letter_grade
FROM students s
CROSS JOIN courses c
WHERE s.student_id IN (1001, 1004) 
  AND c.course_id IN (101, 110); 
  
