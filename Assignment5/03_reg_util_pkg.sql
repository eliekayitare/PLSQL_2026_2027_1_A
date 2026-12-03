- File: 03_reg_util_pkg.sql
-- PACKAGE: reg_util_pkg
-- Purpose: Shared read-only utility and formatting functions (R5, R6, R10)
-- Public : letter_grade, round_score, student_name (2 overloads),
--          seats_left (2 overloads), format_rwf
-- Author : MURISA Francine
ID:20252SEN235
-- ============================================================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- Purpose: Convert numeric score into letter grade (R6)
    -- Params : p_score (IN NUMBER)
    -- Rules  : R6
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a_min THEN
            RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b_min THEN
            RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c_min THEN
            RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d_min THEN
            RETURN 'D';
        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;

    -- Purpose: Round score to nearest 0.5 step (R5)
    -- Params : p_score (IN NUMBER)
    -- Rules  : R5
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
    END round_score;

    -- Purpose: Return formatted full name from student ID
    -- Params : p_student_id (IN NUMBER)
    -- Rules  : None (lookup helper)
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO v_first, v_last
        FROM students
        WHERE student_id = p_student_id;

        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- Purpose: Format first and last name trimmed in proper case
    -- Params : p_first_name (IN VARCHAR2), p_last_name (IN VARCHAR2)
    -- Rules  : None (formatting helper)
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
        v_full VARCHAR2(200);
    BEGIN
        v_full := TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
        RETURN NVL(NULLIF(v_full, ''), 'Unknown student');
    END student_name;

    -- Purpose: Calculate remaining seats for a course by ID
    -- Params : p_course_id (IN NUMBER)
    -- Rules  : R3
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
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
            RETURN NULL;
    END seats_left;

    -- Purpose: Calculate remaining seats for a course by course code via ID overload
    -- Params : p_course_code (IN VARCHAR2)
    -- Rules  : R3
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Purpose: Format a numeric amount as RWF currency string
    -- Params : p_amount (IN NUMBER)
    -- Rules  : R10
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' || TO_CHAR(ROUND(p_amount), 'FM999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

SELECT
    s.student_id,
    reg_util_pkg.student_name(s.student_id) AS name_by_id,
    reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts,
    c.course_code,
    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
    e.score AS raw_score,
    reg_util_pkg.round_score(e.score) AS rounded_score,
    reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS grade,
    reg_util_pkg.format_rwf(c.credits * reg_constants_pkg.c_tuition_per_cred) AS sample_tuition
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id = e.course_id
WHERE ROWNUM <= 5;
