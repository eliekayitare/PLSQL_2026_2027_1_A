-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0 - Packages
-- Phase 2: reg_util_pkg - Shared Functions and Overloading
-- Script : 03_reg_util_pkg.sql
-- Run as : HUSSINA (XEPDB1)
-- Author : Umutoni Hussina | ID: 28222
-- ============================================================

-- PACKAGE SPECIFICATION
-- Public: letter_grade, round_score, overloaded student_name,
-- overloaded seats_left, and format_rwf.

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

-- PACKAGE BODY
CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

-- FUNCTION: letter_grade
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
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

-- FUNCTION: round_score
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score / reg_constants_pkg.c_rounding_step)
               * reg_constants_pkg.c_rounding_step;
    END round_score;

-- FUNCTION: student_name by ID
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_name VARCHAR2(120);
    BEGIN
        SELECT TRIM(first_name || ' ' || last_name)
        INTO v_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN v_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

-- FUNCTION: student_name by first and last name
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name) || ' ' || TRIM(p_last_name));
    END student_name;

-- FUNCTION: seats_left by course ID
-- Returns NULL when the course does not exist.
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max_students NUMBER;
        v_active_count NUMBER;
    BEGIN
        SELECT max_students
        INTO v_max_students
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = p_course_id
          AND UPPER(status) = 'ACTIVE';

        RETURN v_max_students - v_active_count;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

-- FUNCTION: seats_left by course code
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id NUMBER;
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

-- FUNCTION: format_rwf
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN 'RWF ' || TO_CHAR(
            NVL(p_amount, 0),
            'FM999G999G999G990',
            'NLS_NUMERIC_CHARACTERS='',.'''
        );
    END format_rwf;

END reg_util_pkg;
/

-- ============================================================
-- TESTS: confirm specification and body are VALID.
-- ============================================================
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_UTIL_PKG'
ORDER BY object_type;

-- Test each function using real database rows.
SELECT reg_util_pkg.letter_grade(95) AS grade_a,
       reg_util_pkg.round_score(87.3) AS rounded_score,
       reg_util_pkg.student_name(1001) AS name_by_id,
       reg_util_pkg.student_name('umutoni', 'hussina') AS name_by_parts,
       reg_util_pkg.seats_left(103) AS seats_by_id,
       reg_util_pkg.seats_left('CS202') AS seats_by_code,
       reg_util_pkg.format_rwf(1500000) AS formatted_amount
FROM dual;

-- Overloading explanation:
