-- =====================================================================
-- Assignment 5 - Script 03: reg_util_pkg (Phase 2)
--  Semigabo Irakoze Klevis | ID: 27974
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 250
SET PAGESIZE 100

-- ===========================================
/** PACKAGE: reg_util_pkg
-- Purpose: shared read-only helper functions for the Registrar Module (grades, rounding, names, seats, money format)
None of them changes data, so all can be used in SQL.
Public  : letter_grade, round_score, student_name (2 versions), seats_left (2 versions),format_rwf **/
--
-- How Oracle picks an overloaded version:
/** At compile time Oracle compares the call with each version that has
the same name and chooses the one whose parameters match in NUMBER,
ORDER and DATATYPE FAMILY.
* student_name(1001)            -> 1 parameter        -> version 1
 student_name('Ann', 'Lee')    -> 2 parameters       -> version 2
* seats_left(103)               -> NUMBER family      -> version 1
seats_left('CS202')           -> character family   -> version 2
Two versions that both take a single NUMBER (even NUMBER vs INTEGER,
which are the same family) cannot be told apart from a normal call:
Oracle finds two equally good matches and raises PLS-00307
 "too many declarations of ... match this call". **/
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

    -- ===========================================
    -- FUNCTION: letter_grade
    -- Purpose : converts a score to a letter grade
    -- Params  : p_score IN NUMBER
    -- Returns : 'A'-'F', or NULL when the score is NULL
    -- Rules   : R6
    -- ===========================================
    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        -- CASE stops at the first match, so each branch needs only a lower bound
        RETURN CASE
                   WHEN p_score IS NULL                        THEN NULL
                   WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
                   WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
                   WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
                   WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
                   ELSE 'F'
               END;
    END letter_grade;

    -- ===========================================
    -- FUNCTION: round_score
    -- Purpose : rounds a score to the nearest step (0.5)
    -- Params  : p_score IN NUMBER
    -- Returns : rounded score; NULL stays NULL
    -- Rules   : R5
    -- ===========================================
    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        -- 87.3 / 0.5 = 174.6 -> ROUND = 175 -> * 0.5 = 87.5
        RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
               * reg_constants_pkg.c_score_step;
    END round_score;

    -- ===========================================
    -- FUNCTION: student_name (version 2: from the two parts)
    -- Purpose : builds 'First Last', trimmed and in proper case
    -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    -- Returns : the cleaned full name
    -- Rules   : none (used in messages and reports)
    -- Note    : written before version 1 because version 1 calls it
    -- ===========================================
    FUNCTION student_name (p_first_name IN VARCHAR2,
                           p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
    END student_name;

    -- ===========================================
    -- FUNCTION: student_name (version 1: from the ID)
    -- Purpose : looks the student up and returns the full name
    -- Params  : p_student_id IN NUMBER
    -- Returns : 'First Last', or 'Unknown student' if the ID does not exist
    -- Rules   : none (used in messages and reports)
    -- ===========================================
    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO   v_first, v_last
        FROM   students
        WHERE  student_id = p_student_id;

        -- reuse version 2 so the name is built in one place only
        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- ===========================================
    -- FUNCTION: seats_left (version 1: by course ID)
    -- Purpose : free places in a course
    -- Params  : p_course_id IN NUMBER
    -- Returns : max_students - Active enrollments, NULL if no such course
    -- Rules   : R3
    -- ===========================================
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

    -- ===========================================
    -- FUNCTION: seats_left (version 2: by course code)
    -- Purpose : same as version 1, found by course code ('CS202')
    -- Params  : p_course_code IN VARCHAR2
    -- Returns : seats left, NULL if no course has that code
    -- Rules   : R3 (calculation delegated to version 1)
    -- ===========================================
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  course_code = UPPER(TRIM(p_course_code));

        -- the NUMBER argument makes Oracle call version 1
        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ===========================================
    -- FUNCTION: format_rwf
    -- Purpose : formats an amount as Rwandan francs
    -- Params  : p_amount IN NUMBER
    -- Returns : e.g. 'RWF 1,500,000'; NULL for a NULL amount
    -- Rules   : R10 (presentation of tuition)
    -- ===========================================
    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;
        -- FM removes the leading blank TO_CHAR keeps for the sign
        RETURN reg_constants_pkg.c_currency || ' '
               || TO_CHAR(p_amount, 'FM999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

-- ---------------------------------------------------------------------
-- Compilation check: specification and body VALID
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_UTIL_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- Proof: every function used inside one SELECT, on real rows.
-- (Plain SQL cannot read package constants, so the rate is written
--  here in the test query only, never inside a package.)
-- ---------------------------------------------------------------------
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

-- Edge cases, still from SQL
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
