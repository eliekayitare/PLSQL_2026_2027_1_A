-- INSY 8311 - Assignment 4: helper functions
-- These functions return values for SQL or other PL/SQL code; they do not update rows.
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a numeric score to its letter grade.
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2 IS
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
END fn_letter_grade;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns a student's first and last name.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2; 'Unknown student' when no matching ID exists
-- Rules   : R8 logging is performed by procedures; this function is read-only.
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
    v_name VARCHAR2(200);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_name
    FROM students
    WHERE student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
END fn_student_name;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Returns course capacity less its Active enrollment count.
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER; NULL when the course does not exist
-- Rules   : R3
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
    v_seats NUMBER;
BEGIN
    -- Count only Active rows; the LEFT JOIN still returns a course with none.
    SELECT c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END)
    INTO v_seats
    FROM courses c
    LEFT JOIN enrollments e ON e.course_id = c.course_id
    WHERE c.course_id = p_course_id
    GROUP BY c.max_students;
    RETURN v_seats;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Returns the average of a student's graded scores.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimal places; NULL if none are graded
-- Rules   : R7
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_average NUMBER;
BEGIN
    -- AVG ignores NULL scores and returns NULL when there are no graded rows.
    SELECT ROUND(AVG(score), 2)
    INTO v_average
    FROM enrollments
    WHERE student_id = p_student_id
      AND score IS NOT NULL;
    RETURN v_average;
END fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks enrollment eligibility and returns the first failure.
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK' or the first failing rule message)
-- Rules   : R1, R2, R3, R4; checks are made in the required order.
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_existing PLS_INTEGER;
BEGIN
    -- Check student first, as required by the assignment's error order.
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> 'Active' OR v_status IS NULL THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Only look up the course after confirming the student is Active.
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*)
    INTO v_existing
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;
    IF v_existing > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;

    -- Reuse the seat helper instead of repeating the capacity calculation.
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- The first digit in CS501 is 5, so the course needs GPA 3.0 or higher.
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5' AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;
    -- No rule failed, so the caller may proceed with enrollment.
    RETURN 'OK';
END fn_can_enroll;
/

SHOW ERRORS FUNCTION fn_letter_grade
SHOW ERRORS FUNCTION fn_student_name
SHOW ERRORS FUNCTION fn_seats_left
SHOW ERRORS FUNCTION fn_student_average
SHOW ERRORS FUNCTION fn_can_enroll

-- Each query below calls one helper on rows already in the lab schema.
PROMPT === SQL-callable function checks ===
SELECT e.score, fn_letter_grade(e.score) AS letter_grade
FROM enrollments e WHERE e.score IS NOT NULL AND ROWNUM <= 5;
SELECT s.student_id, fn_student_name(s.student_id) AS student_name
FROM students s WHERE ROWNUM <= 5;
SELECT c.course_code, fn_seats_left(c.course_id) AS seats_left
FROM courses c ORDER BY c.course_id;
SELECT s.student_id, fn_student_average(s.student_id) AS average_score
FROM students s WHERE ROWNUM <= 5;
SELECT s.student_id, c.course_id,
       fn_can_enroll(s.student_id, c.course_id) AS enrollment_check
FROM students s CROSS JOIN courses c
WHERE ROWNUM <= 5;
