SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only functions of the Registrar Module (R3, R5, R6)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- How Oracle picks the version of an overloaded function: at compile time it compares the
-- actual arguments of the call with every declaration of that name, by number of arguments
-- and by data type family (and by parameter names in named notation). student_name(1001)
-- has one NUMBER argument, so version 1 runs; student_name('Alice', 'Johnson') has two
-- VARCHAR2 arguments, so version 2 runs. seats_left(103) runs version 1 and
-- seats_left('CS202') runs version 2, because a number and a string are different families.
-- Two versions that both take one NUMBER would have the same signature: Oracle could never
-- tell which one a call means, so the declarations conflict or every call is ambiguous.
-- A different parameter name, mode or return type does not make the signatures different.
CREATE OR REPLACE PACKAGE reg_util_pkg IS
    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;
    FUNCTION student_name (p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;

    FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER;
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    -- -------------------------------------------
    -- letter_grade
    -- Purpose : converts a score to a letter grade
    -- Params  : p_score IN NUMBER
    -- Returns : 'A' to 'F', NULL for a NULL score
    -- Rules   : R6
    -- -------------------------------------------
    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE
                   WHEN p_score IS NULL                              THEN NULL
                   WHEN p_score >= reg_constants_pkg.c_grade_a_min   THEN 'A'
                   WHEN p_score >= reg_constants_pkg.c_grade_b_min   THEN 'B'
                   WHEN p_score >= reg_constants_pkg.c_grade_c_min   THEN 'C'
                   WHEN p_score >= reg_constants_pkg.c_grade_d_min   THEN 'D'
                   ELSE 'F'
               END;
    END letter_grade;

    -- -------------------------------------------
    -- round_score
    -- Purpose : rounds a score to the nearest rounding step (0.5)
    -- Params  : p_score IN NUMBER
    -- Returns : the rounded score, NULL for a NULL score
    -- Rules   : R5
    -- -------------------------------------------
    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN ROUND(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
    END round_score;

    -- -------------------------------------------
    -- student_name (version 1)
    -- Purpose : name of a student found by ID
    -- Params  : p_student_id IN NUMBER
    -- Returns : 'First Last', or 'Unknown student' when the ID does not exist
    -- Rules   : none (used in messages of R8)
    -- -------------------------------------------
    -- The two name parts are handed to version 2, so the name is always built the same way.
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

    -- -------------------------------------------
    -- student_name (version 2)
    -- Purpose : builds a name from two parts
    -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    -- Returns : 'First Last', trimmed and in proper case
    -- Rules   : none
    -- -------------------------------------------
    FUNCTION student_name (p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
    END student_name;

    -- -------------------------------------------
    -- seats_left (version 1)
    -- Purpose : seats still free in a course
    -- Params  : p_course_id IN NUMBER
    -- Returns : max_students minus Active enrollments, NULL if the course does not exist
    -- Rules   : R3
    -- -------------------------------------------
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
        AND    status = reg_constants_pkg.c_enrollment_active;

        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- -------------------------------------------
    -- seats_left (version 2)
    -- Purpose : the same figure, found by course code
    -- Params  : p_course_code IN VARCHAR2
    -- Returns : seats left, NULL if the code does not exist
    -- Rules   : R3
    -- -------------------------------------------
    -- Only the code is translated into an ID here; the calculation stays in version 1.
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- -------------------------------------------
    -- format_rwf
    -- Purpose : formats an amount as text
    -- Params  : p_amount IN NUMBER
    -- Returns : e.g. 'RWF 1,500,000', NULL for a NULL amount
    -- Rules   : R10 (presentation of tuition)
    -- -------------------------------------------
    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE
                   WHEN p_amount IS NULL THEN NULL
                   ELSE 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,999,990')
               END;
    END format_rwf;

END reg_util_pkg;
/

-- ===========================================
-- PHASE 2 TEST: every function called from one SELECT on real rows
-- ===========================================
-- student_name (both versions), letter_grade, round_score, seats_left (both versions)
-- and format_rwf, on the enrollments of students 1001 to 1003.
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)               AS name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name)  AS name_v2,
       c.course_code,
       e.score,
       reg_util_pkg.letter_grade(e.score)                    AS letter,
       reg_util_pkg.round_score(e.score + 0.3)               AS rounded_plus_0_3,
       reg_util_pkg.seats_left(c.course_id)                  AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)           AS course_fee
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
JOIN   courses c     ON c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1003
ORDER BY s.student_id, c.course_code;

-- Edge cases: rounding, a missing student and a missing course
SELECT reg_util_pkg.round_score(87.3)         AS rounded_87_3,
       reg_util_pkg.student_name(9999)        AS unknown_student,
       reg_util_pkg.seats_left('XX999')       AS missing_course_seats,
       reg_util_pkg.format_rwf(1500000)       AS formatted_amount
FROM   dual;
