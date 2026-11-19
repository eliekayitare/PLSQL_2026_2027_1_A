-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Storing the util functions
-- Public : all available functions are public
-- Author : MUGISHA INTWALI Prince | ID: 20253sen036
-- ===========================================

CREATE OR REPLACE PACKAGE reg_util_pkg IS

    FUNCTION letter_grade( p_score IN NUMBER) RETURN VARCHAR2;
    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;
    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;
    FUNCTION student_name (p_first_name IN VARCHAR2, p_last_name IN VARCHAR2)RETURN VARCHAR2;
    FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER;
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER; 
    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/


CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    -- 1. LETTER GRADE (R6)

    FUNCTION letter_grade(p_score IN NUMBER)
    RETURN VARCHAR2
    IS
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


    -- 2. ROUND SCORE (R5)

    FUNCTION round_score(p_score IN NUMBER)
    RETURN NUMBER
    IS
    BEGIN
        RETURN ROUND(
            p_score / reg_constants_pkg.c_rounding_step
        ) * reg_constants_pkg.c_rounding_step;

    END round_score;


    -- 3. STUDENT NAME (VERSION 1)

    FUNCTION student_name(p_student_id IN NUMBER)
    RETURN VARCHAR2
    IS
        v_name VARCHAR2(200);
    BEGIN
        SELECT FIRST_NAME || ' ' || LAST_NAME
        INTO v_name
        FROM STUDENTS
        WHERE STUDENT_ID = p_student_id;

        RETURN INITCAP(TRIM(v_name));

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';

    END student_name;


    -- 4. STUDENT NAME (VERSION 2)

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    )
    RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(
            TRIM(p_first_name || ' ' || p_last_name)
        );

    END student_name;


    -- 5. SEATS LEFT (VERSION 1)

    FUNCTION seats_left(p_course_id IN NUMBER)
    RETURN NUMBER
    IS
        v_seats NUMBER;
    BEGIN
        SELECT
            C.MAX_STUDENTS -
            (
                SELECT COUNT(*)
                FROM ENROLLMENTS E
                WHERE E.COURSE_ID = C.COURSE_ID
                AND E.STATUS = reg_constants_pkg.c_enrollment_active
            )
        INTO v_seats
        FROM COURSES C
        WHERE C.COURSE_ID = p_course_id;

        RETURN v_seats;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;

    END seats_left;


    -- 6. SEATS LEFT (VERSION 2)

    FUNCTION seats_left(p_course_code IN VARCHAR2)
    RETURN NUMBER
    IS
        v_course_id NUMBER;
    BEGIN
        SELECT COURSE_ID
        INTO v_course_id
        FROM COURSES
        WHERE COURSE_CODE = p_course_code;

        -- Call version 1 instead of repeating calculation
        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;

    END seats_left;


    -- 7. FORMAT RWF

    FUNCTION format_rwf(p_amount IN NUMBER)
    RETURN VARCHAR2
    IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' || TO_CHAR(
            p_amount,
            'FM999G999G999G999G990',
            'NLS_NUMERIC_CHARACTERS = ''.,'''
        );

    END format_rwf;


END reg_util_pkg;
/

-- When you have the same function names (overloading) first Oracle examines the arguments supplied when you call the function.
-- based on there order, number, or arrangement the function choose which one to excute.
-- By giving the two functions the same parameters the Oracle has no way to determine which function you intended.
-- Therefore, same parameters alone cannot distinguish overloaded functions. 