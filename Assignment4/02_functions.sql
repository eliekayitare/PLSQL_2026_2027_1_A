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
 
 
-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks the enrollment rules and reports the first one that fails
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK', 'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL' or 'GPA TOO LOW'
-- Rules   : R1, R2, R3, R4
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The checks run in the order required by the brief and return as soon as one fails.
-- R3 reuses fn_seats_left. The first digit of the number in the course code decides R4.
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status  students.status%TYPE;
    v_gpa     students.gpa%TYPE;
    v_code    courses.course_code%TYPE;
    v_already NUMBER;
BEGIN
    -- 1. student must exist
    BEGIN
        SELECT status, gpa
        INTO   v_status, v_gpa
        FROM   students
        WHERE  student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;
 
    -- 2. R1: student must be Active
    IF NVL(v_status, 'none') <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;
 
    -- 3. course must exist
    BEGIN
        SELECT course_code
        INTO   v_code
        FROM   courses
        WHERE  course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;
 
    -- 4. R2: no double enrollment
    SELECT COUNT(*)
    INTO   v_already
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id;
 
    IF v_already > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;
 
    -- 5. R3: seats must be left (reuse fn_seats_left)
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;
 
    -- 6. R4: 500-level courses need a GPA of at least 3.0
    IF SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1) = '5'
       AND v_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;
 
    RETURN 'OK';
END fn_can_enroll;
/
 

-- ===========================================
-- PHASE 1 TEST: every function called from plain SQL on real rows
-- ===========================================
-- fn_seats_left on every course
SELECT course_code, course_name, fn_seats_left(course_id) AS seats_left
FROM   courses
ORDER BY course_code;
 
-- fn_student_name and fn_student_average on the first ten students
SELECT student_id,
       fn_student_name(student_id)    AS student_name,
       fn_student_average(student_id) AS avg_score
FROM   students
WHERE  student_id BETWEEN 1001 AND 1010
ORDER BY student_id;
 
-- fn_letter_grade on the first ten enrollments (enrollment 3 has no score, so NULL)
SELECT enrollment_id, score, fn_letter_grade(score) AS letter_grade
FROM   enrollments
WHERE  enrollment_id <= 10
ORDER BY enrollment_id;
 
-- fn_student_name and fn_seats_left with IDs that do not exist
SELECT fn_student_name(9999) AS unknown_student,
       fn_seats_left(999)    AS missing_course_seats
FROM   dual;
 
-- fn_can_enroll for five different situations
SELECT 1010 AS student_id, 103 AS course_id, fn_can_enroll(1010, 103) AS result FROM dual
UNION ALL
SELECT 1001, 101, fn_can_enroll(1001, 101) FROM dual
UNION ALL
SELECT 1016, 110, fn_can_enroll(1016, 110) FROM dual
UNION ALL
SELECT 9999, 101, fn_can_enroll(9999, 101) FROM dual
UNION ALL
SELECT 1030, 999, fn_can_enroll(1030, 999) FROM dual;
 
