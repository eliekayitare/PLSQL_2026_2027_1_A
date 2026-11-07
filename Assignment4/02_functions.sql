-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4 (Project): The AUCA Registrar Module
-- Phase 1 : Helper Functions (20 pts)
-- Script  : 02_functions.sql
-- Run as  : lecturer (XEPDB1), after 01_setup_and_baseline.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- None of these functions changes data (no INSERT/UPDATE/DELETE,
-- no COMMIT/ROLLBACK), so they can all be called from SELECT.
-- ============================================================


-- ============================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN enrollments.score%TYPE
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6 (90+ A, 80+ B, 70+ C, 60+ D, below 60 F)
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN enrollments.score%TYPE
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


-- ============================================
-- FUNCTION: fn_student_name
-- Purpose : returns the first and last name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 ('First Last'), or 'Unknown student'
--           when the ID does not exist
-- Rules   : none (helper used by the messages of the procedures)
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
    v_first_name students.first_name%TYPE;
    v_last_name  students.last_name%TYPE;
BEGIN
    SELECT first_name, last_name
    INTO   v_first_name, v_last_name
    FROM   students
    WHERE  student_id = p_student_id;

    RETURN v_first_name || ' ' || v_last_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/


-- ============================================
-- FUNCTION: fn_seats_left
-- Purpose : number of free seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER = max_students minus the number of Active
--           enrollments; NULL if the course does not exist
-- Rules   : R3
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
    v_max_students courses.max_students%TYPE;
    v_active_count NUMBER;
BEGIN
    SELECT max_students
    INTO   v_max_students
    FROM   courses
    WHERE  course_id = p_course_id;

    SELECT COUNT(*)
    INTO   v_active_count
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status    = 'Active';

    RETURN v_max_students - v_active_count;
EXCEPTION
    WHEN NO_DATA_FOUND THEN      -- the course does not exist
        RETURN NULL;
END fn_seats_left;
/


-- ============================================
-- FUNCTION: fn_student_average
-- Purpose : average of the student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals, or NULL when the
--           student has no graded score (or does not exist)
-- Rules   : R7 (the average used by the GPA calculation)
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_average NUMBER;
BEGIN
    -- AVG ignores NULL scores and returns NULL when no row qualifies
    SELECT ROUND(AVG(score), 2)
    INTO   v_average
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    score IS NOT NULL;

    RETURN v_average;
END fn_student_average;
/


-- ============================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 - 'OK', or the FIRST rule that fails,
--           checked in this order:
--             'STUDENT NOT FOUND'
--             'STUDENT NOT ACTIVE'  (R1)
--             'COURSE NOT FOUND'
--             'ALREADY ENROLLED'    (R2)
--             'COURSE FULL'         (R3, uses fn_seats_left)
--             'GPA TOO LOW'         (R4)
-- Rules   : R1, R2, R3, R4
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    c_active_status CONSTANT students.status%TYPE := 'Active';
    c_min_gpa_500   CONSTANT students.gpa%TYPE    := 3.0;

    v_status        students.status%TYPE;
    v_gpa           students.gpa%TYPE;
    v_course_code   courses.course_code%TYPE;
    v_existing      NUMBER;
BEGIN
    -- 1. Does the student exist?
    BEGIN
        SELECT status, gpa
        INTO   v_status, v_gpa
        FROM   students
        WHERE  student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- 2. R1: only Active students may enroll
    IF v_status IS NULL OR v_status <> c_active_status THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3. Does the course exist?
    BEGIN
        SELECT course_code
        INTO   v_course_code
        FROM   courses
        WHERE  course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4. R2: no second enrollment in the same course
    --    (any status: ENROLLMENTS has UNIQUE(student_id, course_id))
    SELECT COUNT(*)
    INTO   v_existing
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id;

    IF v_existing > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5. R3: the course must have a free seat
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6. R4: 500-level courses (first digit of the code number is 5)
    --    require a GPA of at least 3.0
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
       AND NVL(v_gpa, 0) < c_min_gpa_500 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/


-- ============================================================
-- Proof that the functions work inside SQL (one SELECT that
-- calls all five functions on real rows)
-- ============================================================
SELECT e.enrollment_id,
       fn_student_name(e.student_id)             AS student_name,
       c.course_code,
       fn_seats_left(c.course_id)                AS seats_left,
       e.score,
       fn_letter_grade(e.score)                  AS letter_grade,
       fn_student_average(e.student_id)          AS student_average,
       fn_can_enroll(e.student_id, c.course_id)  AS can_enroll
FROM   enrollments e
JOIN   courses c ON c.course_id = e.course_id
ORDER BY e.enrollment_id
FETCH FIRST 15 ROWS ONLY;

-- ============================================================
-- Edge cases (boundaries, NULL and unknown IDs)
-- ============================================================
SELECT fn_letter_grade(95)    AS g_95,
       fn_letter_grade(89.5)  AS g_89_5,
       fn_letter_grade(80)    AS g_80,
       fn_letter_grade(70)    AS g_70,
       fn_letter_grade(60)    AS g_60,
       fn_letter_grade(59.5)  AS g_59_5,
       fn_letter_grade(NULL)  AS g_null
FROM   dual;

SELECT fn_student_name(1001)        AS known_student,
       fn_student_name(9999)        AS unknown_student,
       fn_seats_left(101)           AS seats_course_101,
       fn_seats_left(999)           AS seats_unknown_course,
       fn_student_average(1001)     AS average_1001,
       fn_student_average(9999)     AS average_unknown
FROM   dual;

SELECT fn_can_enroll(1010, 103)  AS ok_case,
       fn_can_enroll(1001, 101)  AS already_enrolled,
       fn_can_enroll(1016, 110)  AS gpa_too_low,
       fn_can_enroll(9999, 101)  AS student_not_found,
       fn_can_enroll(1030, 999)  AS course_not_found
FROM   dual;

-- ============================================================
-- Compile check: all five functions must be VALID
-- ============================================================
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                       'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL')
ORDER BY object_name;
