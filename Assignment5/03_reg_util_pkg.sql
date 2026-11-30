
-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
-- Phase 2: Utility Package
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- =========================================================

-- PACKAGE : reg_util_pkg
-- Purpose : Shared utility functions and overloaded routines.
-- Public  : letter_grade, round_score, student_name (2),
--           seats_left (2), format_rwf.
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- =========================================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    FUNCTION letter_grade(
        p_score NUMBER
    ) RETURN VARCHAR2;

    FUNCTION round_score(
        p_score NUMBER
    ) RETURN NUMBER;

    FUNCTION student_name(
        p_student_id NUMBER
    ) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name VARCHAR2,
        p_last_name VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(
        p_course_id NUMBER
    ) RETURN NUMBER;

    FUNCTION seats_left(
        p_course_code VARCHAR2
    ) RETURN NUMBER;

    FUNCTION format_rwf(
        p_amount NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg;


CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- -----------------------------------------------------
    -- Function: letter_grade
    -- Purpose : Convert a score into a letter grade (R6).
    -- Parameter: p_score - numeric score.
    -- -----------------------------------------------------
    FUNCTION letter_grade(
        p_score NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a THEN
            RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b THEN
            RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c THEN
            RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d THEN
            RETURN 'D';
        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;


    -- -----------------------------------------------------
    -- Function: round_score
    -- Purpose : Round a score to the nearest 0.5 (R5).
    -- Parameter: p_score - numeric score.
    -- -----------------------------------------------------
    FUNCTION round_score(
        p_score NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN ROUND(
            p_score / reg_constants_pkg.c_round_step
        ) * reg_constants_pkg.c_round_step;
    END round_score;


    -- -----------------------------------------------------
    -- Function: student_name (version 1)
    -- Purpose : Find a student's full name by student ID.
    -- Parameter: p_student_id - student identifier.
    -- -----------------------------------------------------
    FUNCTION student_name(
        p_student_id NUMBER
    ) RETURN VARCHAR2
    IS
        v_name VARCHAR2(200);
    BEGIN
        SELECT INITCAP(TRIM(first_name || ' ' || last_name))
        INTO v_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN v_name;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;


    -- -----------------------------------------------------
    -- Function: student_name (version 2)
    -- Purpose : Build a proper-case name from two parts.
    -- Parameters: p_first_name, p_last_name.
    -- -----------------------------------------------------
    FUNCTION student_name(
        p_first_name VARCHAR2,
        p_last_name VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(
            TRIM(p_first_name || ' ' || p_last_name)
        );
    END student_name;


    -- -----------------------------------------------------
    -- Function: seats_left (version 1)
    -- Purpose : Calculate available seats using course ID.
    -- Parameter: p_course_id - course identifier.
    -- -----------------------------------------------------
    FUNCTION seats_left(
        p_course_id NUMBER
    ) RETURN NUMBER
    IS
        v_max_students NUMBER;
        v_enrolled NUMBER;
    BEGIN
        SELECT max_students
        INTO v_max_students
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_enrolled
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = reg_constants_pkg.c_enrollment_active_status;

        RETURN GREATEST(v_max_students - v_enrolled, 0);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- -----------------------------------------------------
    -- Function: seats_left (version 2)
    -- Purpose : Calculate available seats using course code.
    -- Parameter: p_course_code - course code.
    -- Calls version 1 to avoid repeating the calculation.
    -- -----------------------------------------------------
    FUNCTION seats_left(
        p_course_code VARCHAR2
    ) RETURN NUMBER
    IS
        v_course_id NUMBER;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(course_code) = UPPER(p_course_code);

        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- -----------------------------------------------------
    -- Function: format_rwf
    -- Purpose : Format an amount as RWF currency.
    -- Parameter: p_amount - numeric amount.
    -- -----------------------------------------------------
    FUNCTION format_rwf(
        p_amount NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN 'RWF ' || TO_CHAR(
            p_amount,
            'FM999G999G999G990'
        );
    END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE BODY reg_util_pkg;


-- Verify specification and body
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REG_UTIL_PKG'
ORDER BY OBJECT_TYPE;
