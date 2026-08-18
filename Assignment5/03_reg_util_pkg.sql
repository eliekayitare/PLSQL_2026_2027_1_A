NAMES:INEZA Hope
ID:20252SEN107

-- PHASE 2: REG_UTIL_PKG

-- 1. PACKAGE SPECIFICATION

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

-- 2. PACKAGE BODY:


CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS


    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= 90 THEN
            RETURN 'A';
        ELSIF p_score >= 80 THEN
            RETURN 'B';
        ELSIF p_score >= 70 THEN
            RETURN 'C';
        ELSIF p_score >= 60 THEN
            RETURN 'D';
        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;


    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score * 2) / 2;
    END round_score;

  
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_name VARCHAR2(101);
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


    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name) || ' ' || TRIM(p_last_name));
    END student_name;


    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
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
          AND status = 'Active';

        RETURN v_max_students - v_enrolled;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id NUMBER;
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

    -- Format an amount in Rwandan francs
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999G999G999G990');
    END format_rwf;

END reg_util_pkg;
/


test results:SELECT
    reg_util_pkg.letter_grade(95) AS grade_a,
    reg_util_pkg.letter_grade(75) AS grade_c,
    reg_util_pkg.round_score(87.26) AS rounded_score,
    reg_util_pkg.student_name('hope', 'ineza') AS full_name,
    reg_util_pkg.format_rwf(1500000) AS tuition
FROM dual;


SELECT
    reg_util_pkg.seats_left(101) AS seats_by_id,
    reg_util_pkg.seats_left('CS101') AS seats_by_code
FROM dual;