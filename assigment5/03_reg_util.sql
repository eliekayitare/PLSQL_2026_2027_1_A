-- =====================================================================
-- Assignment 5 - Script 03: reg_util_pkg (Phase 2)
-- Author : Shumbusho Benjamin B | ID: 28841
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 250
SET PAGESIZE 100

-- =====================================================================
-- PACKAGE: reg_util_pkg
-- Read-only helper functions for letter grades, score rounding, student
-- name formatting, open seat counts, and RWF currency formatting. Because
-- these functions do not alter database state, they can run directly in SQL.
--
-- Notes on overloading:
-- Oracle resolves overloaded calls at compile time by parameter count,
-- position, and datatype family:
--   * student_name(1001)         -> 1 arg (NUMBER)       -> lookup by ID
--   * student_name('Ann', 'Lee') -> 2 args (VARCHAR2)    -> format parts
--   * seats_left(103)            -> NUMBER               -> lookup by course_id
--   * seats_left('CS202')        -> VARCHAR2             -> lookup by course_code
-- Two single-NUMBER overloads (for example NUMBER and INTEGER) would be
-- ambiguous and raise PLS-00307.
-- =====================================================================
CREATE OR REPLACE PACKAGE reg_util_pkg IS

    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score  (p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;

    FUNCTION student_name (p_first_name IN VARCHAR2,
                           p_last_name  IN VARCHAR2) RETURN VARCHAR2;

    FUNCTION seats_left   (p_course_id IN NUMBER) RETURN NUMBER;

    FUNCTION seats_left   (p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf   (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    -- =================================================================
    -- FUNCTION: letter_grade (Rule R6)
    -- Converts a numeric score into a letter grade (A-F) using the
    -- thresholds in reg_constants_pkg, or returns NULL when score is NULL.
    -- =================================================================
    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        -- Checked from highest cutoff down so each branch only tests its floor
        RETURN CASE
                   WHEN p_score IS NULL                        THEN NULL
                   WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
                   WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
                   WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
                   WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
                   ELSE 'F'
               END;
    END letter_grade;

    -- =================================================================
    -- FUNCTION: round_score (Rule R5)
    -- Rounds p_score to the nearest reg_constants_pkg.c_score_step (0.5).
    -- Returns NULL if p_score is NULL.
    -- =================================================================
    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        -- For instance: 87.3 / 0.5 = 174.6 -> ROUND gives 175 -> * 0.5 = 87.5
        RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
               * reg_constants_pkg.c_score_step;
    END round_score;

    -- =================================================================
    -- FUNCTION: student_name (2-arg overload: first and last name)
    -- Trims extra spaces and capitalizes each word cleanly. Placed above
    -- the 1-arg overload so it is already declared when called there.
    -- =================================================================
    FUNCTION student_name (p_first_name IN VARCHAR2,
                           p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
    END student_name;

    -- =================================================================
    -- FUNCTION: student_name (1-arg overload: by student_id)
    -- Retrieves the student's name and passes both parts to the 2-arg
    -- overload. Returns 'Unknown student' if no matching ID exists.
    -- =================================================================
    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO   v_first, v_last
        FROM   students
        WHERE  student_id = p_student_id;

        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- =================================================================
    -- FUNCTION: seats_left (overload 1: by course_id, Rule R3)
    -- Returns available seats (max_students minus Active enrollments), or
    -- NULL when the course ID does not exist.
    -- =================================================================
    FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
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
        AND    status    = reg_constants_pkg.c_enrollment_active;

        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- =================================================================
    -- FUNCTION: seats_left (overload 2: by course_code, Rule R3)
    -- Matches p_course_code (trimmed, case-insensitive) to a course_id
    -- and delegates to the NUMBER overload. Returns NULL if not found.
    -- =================================================================
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  course_code = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- =================================================================
    -- FUNCTION: format_rwf (Rule R10 display helper)
    -- Formats a number as 'RWF <amount>' with comma grouping, or returns
    -- NULL when p_amount is NULL.
    -- =================================================================
    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;
        -- FM removes leading and trailing padding added by TO_CHAR
        RETURN reg_constants_pkg.c_currency || ' '
               || TO_CHAR(p_amount, 'FM999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

-- Verify package spec and body compilation status
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_UTIL_PKG'
ORDER  BY object_type;

-- Exercise reg_util_pkg functions across sample enrollments
-- (Plain SQL cannot read package constants directly, so 150000 is used here)
SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)              AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts,
       c.course_code,
       e.score,
       reg_util_pkg.round_score(e.score)                    AS rounded,
       reg_util_pkg.letter_grade(e.score)                   AS r6_grade,
       reg_util_pkg.seats_left(c.course_id)                 AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)               AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)          AS course_tuition
FROM   enrollments e
       JOIN students s ON s.student_id = e.student_id
       JOIN courses  c ON c.course_id  = e.course_id
WHERE  e.student_id IN (1001, 1010, 1016)
ORDER  BY e.student_id, c.course_code;

-- Test edge cases and missing records via DUAL
SELECT reg_util_pkg.letter_grade(NULL)              AS null_grade,
       reg_util_pkg.round_score(87.3)               AS r_87_3,
       reg_util_pkg.round_score(64.75)              AS r_64_75,
       reg_util_pkg.student_name(9999)              AS missing_student,
       reg_util_pkg.student_name('  jane ', ' DOE') AS cleaned_name,
       reg_util_pkg.seats_left(999)                 AS missing_id,
       reg_util_pkg.seats_left('XX999')             AS missing_code,
       reg_util_pkg.seats_left(103)                 AS seats_103,
       reg_util_pkg.seats_left('CS202')             AS seats_cs202,
       reg_util_pkg.format_rwf(1500000)             AS rwf
FROM   dual;
