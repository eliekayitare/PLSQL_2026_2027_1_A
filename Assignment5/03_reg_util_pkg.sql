-- ===========================================================
-- PACKAGE : reg_util_pkg
-- Purpose : Shared helper functions for the Registrar Module
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================================

CREATE OR REPLACE PACKAGE reg_util_pkg IS
    -- R6: 
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
    
    -- R5: 
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;
    
    -- Overload 1: Get name by student ID
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
    
    -- Overload 2: Format name from parts
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;
    
    -- Overload 1: Get seats left by course ID
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;
    
    -- Overload 2: Get seats left by course code
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;
    
    
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    -- R6: 
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN RETURN NULL; END IF;
        IF p_score >= reg_constants_pkg.c_grade_a THEN RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b THEN RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c THEN RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d THEN RETURN 'D';
        ELSE RETURN 'F';
        END IF;
    END letter_grade;

    -- R5:
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN RETURN NULL; END IF;
        -- Multiply by 2, round, divide by 2 (e.g., 87.3 -> 174.6 -> 175 -> 87.5)
        RETURN ROUND(p_score * 2) / 2;
    END round_score;

    -- Overload 1: Get name by student ID
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_name VARCHAR2(100);
    BEGIN
        SELECT first_name || ' ' || last_name INTO v_name
        FROM students WHERE student_id = p_student_id;
        RETURN v_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
    END student_name;

    -- Overload 2: 
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name) || ' ' || TRIM(p_last_name));
    END student_name;

    -- Overload 1: 
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max NUMBER;
        v_active NUMBER;
    BEGIN
        SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
        SELECT COUNT(*) INTO v_active FROM enrollments 
        WHERE course_id = p_course_id AND status = reg_constants_pkg.c_status_active;
        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END seats_left;

    -- Overload 2: 
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id NUMBER;
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = p_course_code;
        -- Call the first version instead of repeating the calculation
        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END seats_left;

    -- Format amount as currency string
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN RETURN NULL; END IF;
        RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,999');
    END format_rwf;

END reg_util_pkg;
/