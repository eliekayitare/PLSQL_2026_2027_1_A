-- =====================================================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared, read-only helper functions for the Registrar Module
--           (R5, R6, R3, R10 formatting). None of them change data, so
--           all of them can be called inside a SELECT statement.
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- =====================================================================
-- How Oracle picks an overloaded version:
--   When a call is compiled, Oracle compares the actual parameters with
--   the formal parameters of every version that has the same name: the
--   NUMBER OF parameters and their DATA TYPE FAMILY (number, character,
--   date...). student_name(1001) has one numeric argument, so it can only
--   be version 1; student_name('ana', 'uwase') has two character arguments,
--   so it is version 2. seats_left(103) is numeric -> version 1;
--   seats_left('CS202') is character -> version 2. Named notation
--   (p_course_code => ...) also identifies the version.
-- Why two versions that each take one NUMBER would not work:
--   Their signatures would be identical, so Oracle could never tell them
--   apart. The package may still compile, but every call raises
--   PLS-00307 "too many declarations of ... match this call". Different
--   parameter NAMES are not enough for positional calls, and subtypes of
--   the same family (NUMBER / INTEGER / PLS_INTEGER) do not count as
--   different types either.
-- =====================================================================
CREATE OR REPLACE PACKAGE reg_util_pkg AS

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

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- -----------------------------------------------------------------
    -- letter_grade
    -- Purpose : letter grade for a score
    -- Params  : p_score - the (rounded) score, may be NULL
    -- Rules   : R6 (boundaries from reg_constants_pkg); NULL -> NULL
    -- -----------------------------------------------------------------
    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE
                   WHEN p_score IS NULL                          THEN NULL
                   WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN reg_constants_pkg.c_letter_a
                   WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN reg_constants_pkg.c_letter_b
                   WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN reg_constants_pkg.c_letter_c
                   WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN reg_constants_pkg.c_letter_d
                   ELSE reg_constants_pkg.c_letter_f
               END;
    END letter_grade;

    -- -----------------------------------------------------------------
    -- round_score
    -- Purpose : round a score to the nearest step (0.5)
    -- Params  : p_score - raw score, may be NULL
    -- Rules   : R5 (e.g. 87.3 -> 87.5, 87.2 -> 87.0)
    -- -----------------------------------------------------------------
    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
               * reg_constants_pkg.c_score_step;
    END round_score;

    -- -----------------------------------------------------------------
    -- student_name (version 1)
    -- Purpose : full name of a student looked up by id
    -- Params  : p_student_id - STUDENTS.student_id
    -- Rules   : returns 'Unknown student' when the id does not exist;
    --           builds the name with version 2 so formatting is in one place
    -- -----------------------------------------------------------------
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
            RETURN reg_constants_pkg.c_unknown_student;
    END student_name;

    -- -----------------------------------------------------------------
    -- student_name (version 2)
    -- Purpose : build a name from its two parts, trimmed, proper case
    -- Params  : p_first_name, p_last_name
    -- -----------------------------------------------------------------
    FUNCTION student_name (p_first_name IN VARCHAR2,
                           p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
    END student_name;

    -- -----------------------------------------------------------------
    -- seats_left (version 1)
    -- Purpose : free seats in a course
    -- Params  : p_course_id - COURSES.course_id
    -- Rules   : R3 - max_students minus Active enrollments;
    --           NULL when the course does not exist
    -- -----------------------------------------------------------------
    FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
        v_max   courses.max_students%TYPE;
        v_taken NUMBER;
    BEGIN
        SELECT max_students
        INTO   v_max
        FROM   courses
        WHERE  course_id = p_course_id;

        SELECT COUNT(*)
        INTO   v_taken
        FROM   enrollments
        WHERE  course_id = p_course_id
        AND    status    = reg_constants_pkg.c_enroll_active;

        RETURN NVL(v_max, 0) - v_taken;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- -----------------------------------------------------------------
    -- seats_left (version 2)
    -- Purpose : free seats in a course found by its code (e.g. 'CS202')
    -- Params  : p_course_code - COURSES.course_code (case-insensitive)
    -- Rules   : R3 - finds the id, then calls version 1 (no duplicated
    --           calculation); NULL when the code does not exist
    -- -----------------------------------------------------------------
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));

        RETURN seats_left(p_course_id => v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- -----------------------------------------------------------------
    -- format_rwf
    -- Purpose : money as text, e.g. 1500000 -> 'RWF 1,500,000'
    -- Params  : p_amount - amount in RWF, may be NULL
    -- Rules   : R10 (currency from reg_constants_pkg)
    -- -----------------------------------------------------------------
    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN reg_constants_pkg.c_currency || ' '
               || TO_CHAR(p_amount, 'FM999,999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE BODY reg_util_pkg

-- ---------------------------------------------------------------------
-- Proof: every public function called inside one SELECT on real rows
-- ---------------------------------------------------------------------
SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)                 AS name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name)    AS name_v2,
       c.course_code,
       e.score,
       reg_util_pkg.round_score(e.score)                       AS rounded,
       reg_util_pkg.letter_grade(e.score)                      AS letter,
       reg_util_pkg.seats_left(c.course_id)                    AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                  AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)             AS course_fee
FROM   enrollments e
       JOIN students s ON s.student_id = e.student_id
       JOIN courses  c ON c.course_id  = e.course_id
WHERE  ROWNUM <= 10
ORDER  BY e.enrollment_id;

-- edge cases: unknown student / unknown course
SELECT reg_util_pkg.student_name(9999)    AS unknown_student,
       reg_util_pkg.seats_left(999)       AS unknown_course_id,
       reg_util_pkg.seats_left('XX999')   AS unknown_course_code,
       reg_util_pkg.letter_grade(NULL)    AS null_grade,
       reg_util_pkg.round_score(87.3)     AS r_87_3,
       reg_util_pkg.format_rwf(1500000)   AS fmt
FROM   dual;
