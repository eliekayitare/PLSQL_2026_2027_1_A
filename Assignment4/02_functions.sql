-- ===========================================
-- Phase 1: Helper Functions
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- Run order: this script must run after 01_setup_and_baseline.sql
-- ===========================================

SET SERVEROUTPUT ON
SET LINESIZE 200

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
)
RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    END IF;

    RETURN CASE
               WHEN p_score >= 90 THEN 'A'
               WHEN p_score >= 80 THEN 'B'
               WHEN p_score >= 70 THEN 'C'
               WHEN p_score >= 60 THEN 'D'
               ELSE 'F'
           END;
END fn_letter_grade;
/

SHOW ERRORS;

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns a student's first and last name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (first_name || ' ' || last_name), or 'Unknown student' when the ID does not exist
-- Rules   : none (supports R8 log messages and the report output)
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_name VARCHAR2(200);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/

SHOW ERRORS;

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : returns the number of free seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students minus Active enrollments), or NULL when the course does not exist
-- Rules   : R3
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max_students courses.max_students%TYPE;
    v_active_count NUMBER;
BEGIN
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_active_count
    FROM enrollments
    WHERE course_id = p_course_id
      AND status = 'Active';

    RETURN v_max_students - v_active_count;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

SHOW ERRORS;

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : returns the average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (2 decimals), or NULL when nothing is graded
-- Rules   : R7 (used by pr_recalculate_gpa)
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
)
RETURN NUMBER
IS
    v_average NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
    INTO v_average
    FROM enrollments
    WHERE student_id = p_student_id
      AND score IS NOT NULL;

    RETURN v_average;
END fn_student_average;
/

SHOW ERRORS;

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK' or the first failing rule)
-- Rules   : R1, R2, R3, R4
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status      students.status%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count       NUMBER;
    v_gpa         students.gpa%TYPE;
BEGIN
    -- Student must exist
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- R1: student must be Active
    IF v_status IS NULL OR UPPER(v_status) <> 'ACTIVE' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Course must exist
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- R2: no duplicate enrollment
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- R3: course must have a free seat (reuses fn_seats_left)
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- R4: 500-level courses need a GPA of at least 3.0 (NULL GPA treated as 0)
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

SHOW ERRORS;

-- ===========================================
-- Proof: one SELECT that calls all five functions on real rows
-- ===========================================
SELECT s.student_id,
       fn_student_name(s.student_id)                     AS student_name,
       fn_student_average(s.student_id)                  AS avg_score,
       fn_letter_grade(fn_student_average(s.student_id)) AS avg_grade,
       c.course_code,
       fn_seats_left(c.course_id)                        AS seats_left,
       fn_can_enroll(s.student_id, c.course_id)          AS eligibility
FROM students s
CROSS JOIN courses c
ORDER BY s.student_id, c.course_code
FETCH FIRST 20 ROWS ONLY;