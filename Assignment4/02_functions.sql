-- =====================================================================
-- Assignment 4
-- Script 2
-- GAJU Belyse | ID: 28915
-- =====================================================================

SET SERVEROUTPUT ON

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : maps a numeric score to a letter grade
-- Params  : p_score IN enrollments.score%TYPE
-- Returns : VARCHAR2 ('A'-'F'), or NULL when p_score is NULL
-- Rules   : R6
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN enrollments.score%TYPE
) RETURN VARCHAR2
IS
BEGIN
    -- Evaluated top-down so the first matching threshold wins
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
-- Purpose : returns a student's full name for display and log messages
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 ('First Last'), or 'Unknown student' if not found
-- Rules   : none directly (supports R1-R4 messages)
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
-- Purpose : returns remaining open seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students - Active count), or NULL if course missing
-- Rules   : R3
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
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
    AND    status    = 'Active';

    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : computes the average of non-NULL scores for a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals, or NULL if no graded scores exist
-- Rules   : R7
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
    v_avg NUMBER;
BEGIN
    -- AVG ignores NULLs and returns NULL when no matching rows exist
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
-- Purpose : checks whether a student can enroll in a given course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 'OK', or the first failing rule code:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3 (via fn_seats_left), R4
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
    -- Step 1: confirm student exists
    BEGIN
        SELECT status, gpa
        INTO   v_status, v_gpa
        FROM   students
        WHERE  student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Step 2 (R1): student must be Active
    IF NVL(v_status, 'x') <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Step 3: confirm course exists
    BEGIN
        SELECT course_code
        INTO   v_course_code
        FROM   courses
        WHERE  course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Step 4 (R2): block if any enrollment row already exists for this pair,
    -- matching the UNIQUE(student_id, course_id) constraint
    SELECT COUNT(*)
    INTO   v_count
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Step 5 (R3): check seat availability via fn_seats_left
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Step 6 (R4): extract the first digit of course_code to detect 500-level courses
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- Check that all functions compiled cleanly
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'FUNCTION'
AND    object_name LIKE 'FN\_%' ESCAPE '\'
ORDER  BY object_name;

-- Test the functions in SQL against existing rows and CS501 (course 110)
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

-- Edge cases: unknown IDs and NULL score
SELECT fn_student_name(9999)        AS missing_student,
       fn_seats_left(999)           AS missing_course_seats,
       fn_letter_grade(NULL)        AS null_score_grade,
       fn_student_average(9999)     AS missing_student_avg,
       fn_can_enroll(9999, 101)     AS check_missing_student,
       fn_can_enroll(1030, 999)     AS check_missing_course
FROM   dual;