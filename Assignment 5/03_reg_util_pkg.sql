-- Name: NZIZA Ian | ID: 29188

-- ============================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only helper functions for grades, names, seats and money
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : NZIZA Ian | ID: 29188
-- ============================================
CREATE OR REPLACE PACKAGE reg_util_pkg AS
    FUNCTION letter_grade (
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION round_score (
        p_score IN NUMBER
    ) RETURN NUMBER;

    FUNCTION student_name (
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION student_name (
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left (
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION seats_left (
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    FUNCTION format_rwf (
        p_amount IN NUMBER
    ) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- ============================================
    -- FUNCTION: letter_grade
    -- Purpose : turns a score into a letter grade
    -- Params  : p_score IN
    -- Returns : letter A-F, or NULL for a NULL score
    -- Rules   : R6
    -- ============================================
    FUNCTION letter_grade (
        p_score IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN CASE
                   WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
                   WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
                   WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
                   WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
                   ELSE 'F'
               END;
    END letter_grade;

    -- ============================================
    -- FUNCTION: round_score
    -- Purpose : rounds a score to the nearest step
    -- Params  : p_score IN
    -- Returns : the rounded score, or NULL for a NULL score
    -- Rules   : R5
    -- ============================================
    FUNCTION round_score (
        p_score IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_score_step) * reg_constants_pkg.c_score_step;
    END round_score;

    -- Overloading: student_name and seats_left each have two versions.
    -- Oracle picks the version from the number and data types of the arguments
    -- at the call. Two versions with a single NUMBER parameter each would have
    -- the same signature, so Oracle could not tell them apart.

    -- ============================================
    -- FUNCTION: student_name (version 1)
    -- Purpose : full name of a student found by ID
    -- Params  : p_student_id IN
    -- Returns : the name, or 'Unknown student'
    -- Rules   : none
    -- ============================================
    FUNCTION student_name (
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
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
    END student_name;

    -- ============================================
    -- FUNCTION: student_name (version 2)
    -- Purpose : full name built from the two parts
    -- Params  : p_first_name IN, p_last_name IN
    -- Returns : trimmed name in proper case
    -- Rules   : none
    -- ============================================
    FUNCTION student_name (
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
    END student_name;

    -- ============================================
    -- FUNCTION: seats_left (version 1)
    -- Purpose : free seats of a course found by ID
    -- Params  : p_course_id IN
    -- Returns : max_students minus Active enrollments, NULL if no course
    -- Rules   : R3
    -- ============================================
    FUNCTION seats_left (
        p_course_id IN NUMBER
    ) RETURN NUMBER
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
          AND status = reg_constants_pkg.c_enrollment_active;

        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ============================================
    -- FUNCTION: seats_left (version 2)
    -- Purpose : free seats of a course found by code
    -- Params  : p_course_code IN
    -- Returns : same as version 1, NULL if no course
    -- Rules   : R3
    -- ============================================
    FUNCTION seats_left (
        p_course_code IN VARCHAR2
    ) RETURN NUMBER
    IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE course_code = p_course_code;

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ============================================
    -- FUNCTION: format_rwf
    -- Purpose : shows an amount as text
    -- Params  : p_amount IN
    -- Returns : text such as 'RWF 1,500,000', NULL for NULL
    -- Rules   : R10
    -- ============================================
    FUNCTION format_rwf (
        p_amount IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

SELECT c.course_code,
       reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code) AS seats_by_code
FROM courses c;

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts
FROM students s
WHERE ROWNUM <= 10;

SELECT e.enrollment_id,
       e.score,
       reg_util_pkg.round_score(e.score) AS rounded_score,
       reg_util_pkg.letter_grade(e.score) AS letter_grade
FROM enrollments e
WHERE ROWNUM <= 10;

SELECT reg_util_pkg.format_rwf(1500000) AS formatted_amount
FROM dual;
