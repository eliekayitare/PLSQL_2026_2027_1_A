SET SERVEROUTPUT ON;

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- A CASE expression is tested top to bottom, so each WHEN only needs the lower bound.
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2 IS
BEGIN
    RETURN CASE
               WHEN p_score IS NULL THEN NULL
               WHEN p_score >= 90   THEN 'A'
               WHEN p_score >= 80   THEN 'B'
               WHEN p_score >= 70   THEN 'C'
               WHEN p_score >= 60   THEN 'D'
               ELSE 'F'
           END;
END fn_letter_grade;
/


-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns a student's first and last name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 ('First Last'), or 'Unknown student' when the ID does not exist
-- Rules   : none (supports R8 messages)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- SELECT INTO raises NO_DATA_FOUND for a missing ID; the handler turns that into
-- the required text instead of letting the error escape.
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
    v_name VARCHAR2(101);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO   v_name
    FROM   students
    WHERE  student_id = p_student_id;
 
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/


-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : seats still free in a course (max_students minus Active enrollments)
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER, or NULL when the course does not exist
-- Rules   : R3
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The first query doubles as the existence check: a missing course raises
-- NO_DATA_FOUND, which returns NULL. Only reads data, so it can be used in SQL.
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students
    INTO   v_max
    FROM   courses
    WHERE  course_id = p_course_id;
 
    SELECT COUNT(*)
    INTO   v_active
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status = 'Active';
 
    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/


-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals, or NULL when nothing is graded
-- Rules   : R7 (input of the GPA formula)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- AVG ignores NULL scores and returns NULL (no exception) when no row qualifies.
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
    INTO   v_avg
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    score IS NOT NULL;
 
    RETURN v_avg;
END fn_student_average;
/
 
