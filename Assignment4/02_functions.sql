-- =====================================================================
-- Assignment 4
-- Script 02 
-- Semigabo Irakoze Klevis | ID: 27974

-- =====================================================================

SET SERVEROUTPUT ON

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN enrollments.score%TYPE
) RETURN VARCHAR2
IS
BEGIN
    -- CASE stops at the first match, so each branch only needs a lower bound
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
-- Purpose : gives back a student's full name for messages and reports
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 'First Last', or 'Unknown student' if the ID does not exist
-- Rules   : none directly (used in R1-R4 messages)
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
    v_first students.first_name%TYPE;
    v_last  students.last_name%TYPE;
BEGIN
    SELECT first_name, last_name
    INTO   v_first, v_last
    FROM   students
    WHERE  student_id = p_student_id;

    RETURN v_first || ' ' || v_last;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : how many places are still free in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER = max_students - Active enrollments,
--           or NULL if the course does not exist
-- Rules   : R3
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    -- if the course is missing this raises NO_DATA_FOUND -> NULL below
    SELECT max_students
    INTO   v_max
    FROM   courses
    WHERE  course_id = p_course_id;

    SELECT COUNT(*)
    INTO   v_active
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status    = 'Active';

    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of the scores a student has actually received
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals, or NULL if nothing is graded
-- Rules   : R7 (feeds the GPA calculation)

-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
    v_avg NUMBER;
BEGIN
    -- AVG skips NULL scores by itself, and an aggregate with no rows
    -- returns NULL instead of raising NO_DATA_FOUND, so no handler needed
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
-- Purpose : decides whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 'OK', or the first rule that fails, in this order:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3 (through fn_seats_left), R4
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count       NUMBER;
BEGIN
    -- 1. does the student exist?
    BEGIN
        SELECT status, gpa
        INTO   v_status, v_gpa
        FROM   students
        WHERE  student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- 2. R1: only Active students
    IF NVL(v_status, 'x') <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3. does the course exist?
    BEGIN
        SELECT course_code
        INTO   v_course_code
        FROM   courses
        WHERE  course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4. R2: any existing row blocks it, whatever its status,
    --    because ENROLLMENTS has UNIQUE(student_id, course_id)
    SELECT COUNT(*)
    INTO   v_count
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5. R3: reuse fn_seats_left instead of counting again
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6. R4: the level comes from the first digit in the code
    --    (CS501 -> 5, MATH201 -> 2), so no course is hardcoded
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- ---------------------------------------------------------------------
-- Compilation check - every function should say VALID
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'FUNCTION'
AND    object_name LIKE 'FN\_%' ESCAPE '\'
ORDER  BY object_name;

-- ---------------------------------------------------------------------
-- Proof that the functions work inside SQL, on real rows.
-- One row per enrollment of a handful of students, plus a check of
-- each student against CS501 (course 110), which is a 500-level course.
-- ---------------------------------------------------------------------
SELECT e.enrollment_id,
       fn_student_name(e.student_id)                AS student_name,
       c.course_code,
       e.score,
       fn_letter_grade(e.score)                     AS r6_grade,
       e.grade                                      AS stored_grade,
       fn_seats_left(e.course_id)                   AS seats_left,
       fn_student_average(e.student_id)             AS student_avg,
       fn_can_enroll(e.student_id, e.course_id)     AS can_enroll_same_course,
       fn_can_enroll(e.student_id, 110)             AS can_enroll_cs501
FROM   enrollments e
       JOIN courses c ON c.course_id = e.course_id
WHERE  e.student_id IN (1001, 1003, 1010, 1016, 1029)
ORDER  BY e.student_id, c.course_code;

-- Edge cases, still from SQL: missing student, missing course,
-- a NULL score
SELECT fn_student_name(9999)        AS missing_student,
       fn_seats_left(999)           AS missing_course_seats,
       fn_letter_grade(NULL)        AS null_score_grade,
       fn_student_average(9999)     AS missing_student_avg,
       fn_can_enroll(9999, 101)     AS check_missing_student,
       fn_can_enroll(1030, 999)     AS check_missing_course
FROM   dual;
