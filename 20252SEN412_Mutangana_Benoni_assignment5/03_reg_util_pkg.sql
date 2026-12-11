-- ============================================================
-- AUCA - INSY 8311 Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
--
-- File   : 03_reg_util_pkg.sql
-- Phase  : 2 - reg_util_pkg, shared functions and overloading
-- Author : Mutangana Benoni | ID: 20252SEN412
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : read-only helper functions shared by the whole
--           module (R5, R6, R3, R10 formatting). Nothing here
--           changes data, so every function may be called from
--           inside a SELECT statement.
-- Public  : letter_grade, round_score,
--           student_name (2 versions: by id, by name parts),
--           seats_left  (2 versions: by course_id, by course_code),
--           format_rwf
-- Private : none in the specification; the body holds no private
--           routine either, because all six functions are part of
--           the agreed interface.
-- Depends : reg_constants_pkg (every fixed value comes from there)
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg
IS

    -- R6: letter grade of a score; NULL when the score is NULL.
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    -- R5: score rounded to the nearest half mark.
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    -- Version 1: full name of a stored student, or 'Unknown student'.
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

    -- Version 2: the same name built from two parts, trimmed and
    -- in proper case. Used when the row is already in hand.
    FUNCTION student_name(p_first_name IN VARCHAR2,
                          p_last_name  IN VARCHAR2) RETURN VARCHAR2;

    -- R3 version 1: max_students minus Active enrollments;
    -- NULL when the course does not exist.
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

    -- R3 version 2: the same answer found by course code. It calls
    -- version 1 so that the capacity calculation exists only once.
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    -- R10 presentation: 1500000 becomes 'RWF 1,500,000'.
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;

    -- ------------------------------------------------------------
    -- HOW ORACLE CHOOSES BETWEEN TWO VERSIONS (overload resolution)
    -- ------------------------------------------------------------
    -- Oracle does not look at the name of a routine alone. It builds
    -- a signature from the formal parameter list: how many
    -- parameters there are and which data type family each one
    -- belongs to, in order. At the call site it compares the
    -- arguments supplied against the signatures of every routine
    -- with that name in the package and picks the one that matches.
    --
    --   student_name(1001)              -> one NUMBER   -> version 1
    --   student_name('jean', 'uwase')   -> two VARCHAR2 -> version 2
    --   seats_left(103)                 -> one NUMBER   -> version 1
    --   seats_left('CS202')             -> one VARCHAR2 -> version 2
    --
    -- Two versions that both take a single NUMBER parameter would
    -- not work. Their signatures would be identical - one numeric
    -- parameter - because the parameter NAME and the RETURN type are
    -- not part of the signature. Oracle would reject the package at
    -- compile time (PLS-00305, "previous use of ... conflicts with
    -- this use"), or, if the conflict only shows at the call, it
    -- could not decide which body to run (PLS-00307, "too many
    -- declarations of ... match this call"). For the same reason two
    -- versions cannot differ only by VARCHAR2 against CHAR, or by
    -- NUMBER against INTEGER: those pairs are in the same data type
    -- family and therefore produce the same signature. Overloading
    -- needs a difference Oracle can see in the argument list itself,
    -- as the two pairs above do.
    -- ------------------------------------------------------------

END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg

CREATE OR REPLACE PACKAGE BODY reg_util_pkg
IS

    -- ===========================================
    -- FUNCTION: letter_grade
    -- Purpose : converts a score into its letter grade.
    -- Params  : p_score IN NUMBER - the score, may be NULL
    -- Returns : 'A'..'F', or NULL when p_score is NULL
    -- Rules   : R6 (all bounds from reg_constants_pkg)
    -- ===========================================
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2
    IS
    BEGIN
        -- A searched CASE expression reads the rule straight off the
        -- table in the assignment, boundary by boundary.
        RETURN CASE
                   WHEN p_score IS NULL
                        THEN NULL
                   WHEN p_score >= reg_constants_pkg.c_grade_a_min
                        THEN reg_constants_pkg.c_grade_a
                   WHEN p_score >= reg_constants_pkg.c_grade_b_min
                        THEN reg_constants_pkg.c_grade_b
                   WHEN p_score >= reg_constants_pkg.c_grade_c_min
                        THEN reg_constants_pkg.c_grade_c
                   WHEN p_score >= reg_constants_pkg.c_grade_d_min
                        THEN reg_constants_pkg.c_grade_d
                   ELSE reg_constants_pkg.c_grade_f
               END;
    END letter_grade;


    -- ===========================================
    -- FUNCTION: round_score
    -- Purpose : rounds a score to the nearest half mark.
    -- Params  : p_score IN NUMBER - the raw score, may be NULL
    -- Returns : the rounded score, NULL for a NULL score
    -- Rules   : R5 (the step comes from c_score_step)
    -- ===========================================
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        -- Dividing by the step, rounding, then multiplying back is
        -- the general form: it still works if the step ever changes
        -- from 0.5 to another value in reg_constants_pkg.
        RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
               * reg_constants_pkg.c_score_step;
    END round_score;


    -- ===========================================
    -- FUNCTION: student_name (version 1, by id)
    -- Purpose : reads a stored student's full name.
    -- Params  : p_student_id IN NUMBER
    -- Returns : 'First Last', or 'Unknown student' when there is no
    --           such student
    -- Rules   : none; read-only helper used in every message
    -- ===========================================
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2
    IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
          INTO v_first, v_last
          FROM students
         WHERE student_id = p_student_id;

        -- Version 1 delegates the formatting to version 2, so the
        -- two versions can never disagree about how a name looks.
        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;


    -- ===========================================
    -- FUNCTION: student_name (version 2, by name parts)
    -- Purpose : builds a display name from two parts.
    -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    -- Returns : the trimmed name in proper case; NULL only when
    --           both parts are empty
    -- Rules   : none
    -- ===========================================
    FUNCTION student_name(p_first_name IN VARCHAR2,
                          p_last_name  IN VARCHAR2) RETURN VARCHAR2
    IS
        v_name VARCHAR2(200);
    BEGIN
        v_name := TRIM(TRIM(p_first_name) || ' ' || TRIM(p_last_name));

        IF v_name IS NULL THEN
            RETURN NULL;
        END IF;

        -- INITCAP gives 'Jean Uwase' whatever case the parts had.
        RETURN INITCAP(v_name);
    END student_name;


    -- ===========================================
    -- FUNCTION: seats_left (version 1, by course_id)
    -- Purpose : how many places are still free in a course.
    -- Params  : p_course_id IN NUMBER
    -- Returns : max_students minus Active enrollments;
    --           NULL when the course does not exist
    -- Rules   : R3 ('Active' comes from c_status_active)
    -- ===========================================
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER
    IS
        v_max    courses.max_students%TYPE;
        v_active NUMBER;
    BEGIN
        SELECT max_students
          INTO v_max
          FROM courses
         WHERE course_id = p_course_id;

        SELECT COUNT(*)
          INTO v_active
          FROM enrollments
         WHERE course_id = p_course_id
           AND status = reg_constants_pkg.c_status_active;

        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            -- No such course: the question has no answer.
            RETURN NULL;
    END seats_left;


    -- ===========================================
    -- FUNCTION: seats_left (version 2, by course_code)
    -- Purpose : the same answer for staff who only have the code
    --           printed on the paper form.
    -- Params  : p_course_code IN VARCHAR2 - e.g. 'CS202'
    -- Returns : the result of version 1; NULL when no course has
    --           that code
    -- Rules   : R3, by calling version 1 - the capacity arithmetic
    --           is never repeated here
    -- ===========================================
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER
    IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        IF p_course_code IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT course_id
          INTO v_course_id
          FROM courses
         WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);          -- version 1
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
        WHEN TOO_MANY_ROWS THEN
            -- Defensive: a duplicated code is a data problem, not an
            -- answer this function may invent.
            RETURN NULL;
    END seats_left;


    -- ===========================================
    -- FUNCTION: format_rwf
    -- Purpose : presents an amount of money as readable text.
    -- Params  : p_amount IN NUMBER
    -- Returns : e.g. 'RWF 1,500,000'; NULL for a NULL amount
    -- Rules   : R10 presentation (currency from c_currency_code)
    -- ===========================================
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2
    IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        -- The commas are written into the format model itself, so the
        -- separator does not change with the session's NLS settings.
        -- FM removes the padding blanks TO_CHAR would otherwise add.
        RETURN reg_constants_pkg.c_currency_code || ' ' ||
               TO_CHAR(ROUND(p_amount), 'FM999,999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE BODY reg_util_pkg

PROMPT
PROMPT --- Compilation status of reg_util_pkg

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REG_UTIL_PKG'
 ORDER BY object_type;

PROMPT
PROMPT ============================================================
PROMPT PHASE 2 PROOF: one query that calls every public function
PROMPT on real rows, which is only possible because none of them
PROMPT changes data.
PROMPT ============================================================

-- The rate literal below is in a VERIFICATION QUERY, not in package
-- code. A package constant cannot be named in a SELECT list, so a
-- test query that wants an amount must supply the number itself.
-- Inside reg_util_pkg, registrar_pkg and report_pkg every such value
-- comes from reg_constants_pkg and no literal appears.

SELECT e.enrollment_id,
       reg_util_pkg.student_name(s.student_id)                AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)   AS name_by_parts,
       c.course_code,
       e.score                                                AS stored_score,
       reg_util_pkg.round_score(e.score)                      AS rounded_score,
       reg_util_pkg.letter_grade(e.score)                      AS computed_grade,
       reg_util_pkg.seats_left(c.course_id)                   AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                 AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)            AS course_fee
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses  c ON c.course_id  = e.course_id
 WHERE e.student_id BETWEEN 1001 AND 1005
 ORDER BY e.enrollment_id
 FETCH FIRST 10 ROWS ONLY;

PROMPT
PROMPT --- Rounding and grade boundaries, including NULL handling

SELECT t.raw_score,
       reg_util_pkg.round_score(t.raw_score) AS rounded,
       reg_util_pkg.letter_grade(reg_util_pkg.round_score(t.raw_score)) AS grade
  FROM (SELECT 87.3  AS raw_score FROM dual UNION ALL
        SELECT 87.8        FROM dual UNION ALL
        SELECT 89.9        FROM dual UNION ALL
        SELECT 90          FROM dual UNION ALL
        SELECT 79.75       FROM dual UNION ALL
        SELECT 59.9        FROM dual UNION ALL
        SELECT NULL        FROM dual) t
 ORDER BY t.raw_score NULLS LAST;

PROMPT
PROMPT --- Overloading: both versions of seats_left agree
PROMPT --- (test P7 expects 14 from both for CS202)

SELECT c.course_id,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id)   AS by_id,
       reg_util_pkg.seats_left(c.course_code) AS by_code,
       CASE WHEN reg_util_pkg.seats_left(c.course_id) =
                 reg_util_pkg.seats_left(c.course_code)
            THEN 'SAME' ELSE 'DIFFERENT' END  AS comparison
  FROM courses c
 ORDER BY c.course_id;

PROMPT
PROMPT --- Unknown student and unknown course

SELECT reg_util_pkg.student_name(999999)   AS unknown_student,
       reg_util_pkg.seats_left('XX999')    AS unknown_code,
       reg_util_pkg.seats_left(-1)         AS unknown_id,
       reg_util_pkg.format_rwf(1500000)    AS formatted_amount
  FROM dual;

PROMPT
PROMPT ============================================================
PROMPT END OF PHASE 2
PROMPT ============================================================
