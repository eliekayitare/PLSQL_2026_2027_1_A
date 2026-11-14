-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5 (Project): Registrar Module 2.0 - Packages
-- Phase 2 : reg_util_pkg - shared functions and overloading (15 pts)
-- Script  : 03_reg_util_pkg.sql
-- Run as  : lecturer (XEPDB1), after 02_reg_constants_pkg.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 250
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared helper functions of the module (R5, R6, R3).
--           None of them changes data, so all of them can be
--           called from a SELECT statement.
-- Public  : letter_grade, round_score,
--           student_name (2 versions: by ID, by first/last name),
--           seats_left   (2 versions: by course ID, by course code),
--           format_rwf
-- Uses    : reg_constants_pkg
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
--
-- HOW ORACLE CHOOSES THE VERSION (overloading)
-- Both student_name and seats_left have two versions with the same
-- name. Oracle decides at COMPILE time which version to run by
-- comparing the number and the DATA TYPES of the arguments in the call:
--   student_name(1001)               -> one NUMBER           -> version 1
--   student_name('alice', 'JOHNSON') -> two VARCHAR2         -> version 2
--   seats_left(103)                  -> a NUMBER             -> version 1
--   seats_left('CS202')              -> a VARCHAR2           -> version 2
-- Two versions that both take ONE NUMBER parameter would not work:
-- their signatures would be identical, so Oracle could not know which
-- one to call (the call would raise PLS-00307: too many declarations
-- match). The names of the parameters and the RETURN type do not count
-- as a difference, only the number and the types of the parameters do.
--
CREATE OR REPLACE PACKAGE reg_util_pkg IS

    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;

    -- version 1: by student ID
    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;
    -- version 2: from the two parts of the name
    FUNCTION student_name (p_first_name IN VARCHAR2,
                           p_last_name  IN VARCHAR2) RETURN VARCHAR2;

    -- version 1: by course ID
    FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER;
    -- version 2: by course code (calls version 1)
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    -- ============================================
    -- FUNCTION: letter_grade
    -- Purpose : converts a score to a letter grade
    -- Params  : p_score IN NUMBER
    -- Returns : 'A' to 'F', NULL when p_score is NULL
    -- Rules   : R6 (limits come from reg_constants_pkg)
    -- ============================================
    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE
                   WHEN p_score IS NULL                           THEN NULL
                   WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
                   WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
                   WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
                   WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
                   ELSE 'F'
               END;
    END letter_grade;

    -- ============================================
    -- FUNCTION: round_score
    -- Purpose : rounds a score to the nearest rounding step (0.5)
    -- Params  : p_score IN NUMBER
    -- Returns : the rounded score (87.3 -> 87.5), NULL stays NULL
    -- Rules   : R5
    -- ============================================
    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_round_step)
               * reg_constants_pkg.c_round_step;
    END round_score;

    -- ============================================
    -- FUNCTION: student_name (version 2, from two parts)
    -- Purpose : builds a clean name from the first and the last name
    -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    -- Returns : trimmed name in proper case ('  aLICE ' -> 'Alice')
    -- Rules   : none (helper)
    -- ============================================
    FUNCTION student_name (p_first_name IN VARCHAR2,
                           p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
    END student_name;

    -- ============================================
    -- FUNCTION: student_name (version 1, by student ID)
    -- Purpose : first and last name of a student
    -- Params  : p_student_id IN NUMBER
    -- Returns : 'First Last' or 'Unknown student' when the ID
    --           does not exist. The name is built by version 2,
    --           so the formatting exists only once.
    -- Rules   : none (helper)
    -- ============================================
    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first_name students.first_name%TYPE;
        v_last_name  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO   v_first_name, v_last_name
        FROM   students
        WHERE  student_id = p_student_id;

        RETURN student_name(v_first_name, v_last_name);   -- version 2
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- ============================================
    -- FUNCTION: seats_left (version 1, by course ID)
    -- Purpose : free seats of a course
    -- Params  : p_course_id IN NUMBER
    -- Returns : max_students minus the Active enrollments;
    --           NULL if the course does not exist
    -- Rules   : R3
    -- ============================================
    FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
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
        AND    status    = reg_constants_pkg.c_enrollment_active;

        RETURN v_max_students - v_active_count;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN      -- the course does not exist
            RETURN NULL;
    END seats_left;

    -- ============================================
    -- FUNCTION: seats_left (version 2, by course code)
    -- Purpose : free seats of a course found by its code ('CS202')
    -- Params  : p_course_code IN VARCHAR2
    -- Returns : the same value as version 1; NULL if the code
    --           does not exist. It calls version 1, the
    --           calculation is not repeated.
    -- Rules   : R3
    -- ============================================
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        -- MAX gives NULL (and not an error) when the code does not exist
        SELECT MAX(course_id)
        INTO   v_course_id
        FROM   courses
        WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));

        IF v_course_id IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN seats_left(v_course_id);                    -- version 1
    END seats_left;

    -- ============================================
    -- FUNCTION: format_rwf
    -- Purpose : writes an amount of money as text
    -- Params  : p_amount IN NUMBER
    -- Returns : 'RWF 1,500,000'; NULL when p_amount is NULL
    -- Rules   : R10 (display of the tuition)
    -- ============================================
    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN 'RWF ' || TO_CHAR(ROUND(p_amount), 'FM999,999,999,999',
                                 'NLS_NUMERIC_CHARACTERS=''.,''');
    END format_rwf;

END reg_util_pkg;
/

-- ============================================================
-- Proof 1: ONE query that calls every public function on real rows
-- (the tuition amount uses the plain number 150000 because a package
--  constant cannot be read directly in a SELECT; it is the same value
--  as reg_constants_pkg.c_tuition_per_credit)
-- ============================================================
COLUMN student_name_v1  FORMAT A16
COLUMN student_name_v2  FORMAT A16
COLUMN course_code      FORMAT A11
COLUMN tuition_text     FORMAT A14

SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)                 AS student_name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name)    AS student_name_v2,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id)                    AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                  AS seats_by_code,
       e.score,
       reg_util_pkg.round_score(e.score)                       AS rounded_score,
       reg_util_pkg.letter_grade(e.score)                      AS letter,
       reg_util_pkg.format_rwf(c.credits * 150000)             AS tuition_text
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
ORDER BY e.enrollment_id
FETCH FIRST 12 ROWS ONLY;

-- ============================================================
-- Proof 2: edge cases
-- ============================================================
SELECT reg_util_pkg.letter_grade(95)    AS g_95,
       reg_util_pkg.letter_grade(90)    AS g_90,
       reg_util_pkg.letter_grade(89.5)  AS g_89_5,
       reg_util_pkg.letter_grade(80)    AS g_80,
       reg_util_pkg.letter_grade(70)    AS g_70,
       reg_util_pkg.letter_grade(60)    AS g_60,
       reg_util_pkg.letter_grade(59.5)  AS g_59_5,
       reg_util_pkg.letter_grade(NULL)  AS g_null
FROM   dual;

SELECT reg_util_pkg.round_score(87.3)   AS r_87_3,
       reg_util_pkg.round_score(91.2)   AS r_91_2,
       reg_util_pkg.round_score(74.75)  AS r_74_75,
       reg_util_pkg.round_score(59.7)   AS r_59_7,
       reg_util_pkg.round_score(100)    AS r_100,
       reg_util_pkg.round_score(NULL)   AS r_null
FROM   dual;

SELECT reg_util_pkg.student_name(1001)                     AS known_student,
       reg_util_pkg.student_name(9999)                     AS unknown_student,
       reg_util_pkg.student_name('  aLICE ', ' johnson')   AS proper_case,
       reg_util_pkg.seats_left(101)                        AS seats_101,
       reg_util_pkg.seats_left('CS101')                    AS seats_cs101,
       reg_util_pkg.seats_left('cs202')                    AS seats_lowercase_code,
       reg_util_pkg.seats_left(999)                        AS seats_unknown_id,
       reg_util_pkg.seats_left('XX999')                    AS seats_unknown_code
FROM   dual;

SELECT reg_util_pkg.format_rwf(1500000)  AS rwf_1_5m,
       reg_util_pkg.format_rwf(2100000)  AS rwf_2_1m,
       reg_util_pkg.format_rwf(0)        AS rwf_zero,
       reg_util_pkg.format_rwf(NULL)     AS rwf_null
FROM   dual;

-- ============================================================
-- Compile check: specification and body VALID, USER_ERRORS empty
-- ============================================================
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_UTIL_PKG'
ORDER BY object_type;

SELECT name, type, line, text
FROM   user_errors
WHERE  name = 'REG_UTIL_PKG';
