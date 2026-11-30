
-- =========================================================
-- INSY 8311 - Assignment 5
-- Student Name: Gusenga Arnold
-- Student ID: 29820
-- Phase 2: Utility Package
-- File: 03_reg_util_pkg.sql
-- =========================================================


-- =========================================================
-- PACKAGE SPECIFICATION
-- =========================================================

CREATE OR REPLACE PACKAGE reg_util_pkg IS

    -- -----------------------------------------------------
    -- FUNCTION 1: Convert a score into a letter grade
    -- -----------------------------------------------------
    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;


    -- -----------------------------------------------------
    -- FUNCTION 2: Round a score to the nearest 0.5
    -- -----------------------------------------------------
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;


    /*
    ========================================================
    FUNCTION OVERLOADING EXPLANATION
    ========================================================

    Oracle identifies which overloaded function to execute
    by checking the number, order and data types of the
    arguments supplied when the function is called.

    STUDENT_NAME:

    1. student_name(p_student_id NUMBER)
       This version is called when one NUMBER argument
       is supplied.

       Example:
       student_name(1001)

    2. student_name(p_first_name VARCHAR2,
                    p_last_name VARCHAR2)
       This version is called when two VARCHAR2 arguments
       are supplied.

       Example:
       student_name('Alice', 'Johnson')


    SEATS_LEFT:

    1. seats_left(p_course_id NUMBER)
       This version is called when a NUMBER course ID
       is supplied.

       Example:
       seats_left(103)

    2. seats_left(p_course_code VARCHAR2)
       This version is called when a VARCHAR2 course code
       is supplied.

       Example:
       seats_left('CS202')


    WHY TWO SINGLE-NUMBER VERSIONS WOULD NOT WORK:

    Oracle cannot distinguish two overloaded functions
    with the same name, same number of parameters and
    same parameter data types.

    For example:

    student_name(p_student_id NUMBER)
    student_name(p_course_id NUMBER)

    These two versions would conflict because both accept
    exactly one NUMBER parameter.

    Changing only the parameter names does not make the
    functions different.

    Therefore, overloaded functions must have different
    valid parameter signatures.
    ========================================================
    */


    -- -----------------------------------------------------
    -- FUNCTION 3: STUDENT_NAME using student ID
    -- -----------------------------------------------------
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;


    -- -----------------------------------------------------
    -- FUNCTION 4: STUDENT_NAME using first and last name
    -- -----------------------------------------------------
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2;


    -- -----------------------------------------------------
    -- FUNCTION 5: SEATS_LEFT using course ID
    -- -----------------------------------------------------
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;


    -- -----------------------------------------------------
    -- FUNCTION 6: SEATS_LEFT using course code
    -- -----------------------------------------------------
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;


    -- -----------------------------------------------------
    -- FUNCTION 7: Format an amount in Rwandan francs
    -- -----------------------------------------------------
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;


END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg;


-- =========================================================
-- PACKAGE BODY
-- =========================================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS


    -- -----------------------------------------------------
    -- FUNCTION 1: LETTER_GRADE
    -- Converts a score into A, B, C, D or F
    -- -----------------------------------------------------
    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2 IS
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


    -- -----------------------------------------------------
    -- FUNCTION 2: ROUND_SCORE
    -- Rounds a score to the nearest 0.5
    -- Example: 87.3 becomes 87.5
    -- -----------------------------------------------------
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER IS
    BEGIN

        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_rounding_step
        ) * reg_constants_pkg.c_rounding_step;

    END round_score;


    -- -----------------------------------------------------
    -- FUNCTION 3: STUDENT_NAME using student ID
    -- Retrieves a student's full name from STUDENTS
    -- -----------------------------------------------------
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2 IS

        v_name VARCHAR2(101);

    BEGIN

        SELECT first_name || ' ' || last_name
        INTO v_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN v_name;

    END student_name;


    -- -----------------------------------------------------
    -- FUNCTION 4: STUDENT_NAME using first and last name
    -- Builds a full name from the supplied values
    -- -----------------------------------------------------
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2 IS

    BEGIN

        RETURN TRIM(
            p_first_name || ' ' || p_last_name
        );

    END student_name;


    -- -----------------------------------------------------
    -- FUNCTION 5: SEATS_LEFT using course ID
    -- Calculates the number of remaining active seats
    -- -----------------------------------------------------
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER IS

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
          AND status = reg_constants_pkg.c_enrollment_active;


        RETURN GREATEST(
            v_max_students - v_enrolled,
            0
        );

    END seats_left;


    -- -----------------------------------------------------
    -- FUNCTION 6: SEATS_LEFT using course code
    -- Finds the course ID and calls the NUMBER version
    -- -----------------------------------------------------
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER IS

        v_course_id NUMBER;

    BEGIN

        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE course_code = p_course_code;

        RETURN seats_left(v_course_id);

    END seats_left;


    -- -----------------------------------------------------
    -- FUNCTION 7: FORMAT_RWF
    -- Formats an amount in Rwandan francs
    -- -----------------------------------------------------
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2 IS

    BEGIN

        RETURN 'RWF ' ||
               TO_CHAR(
                   p_amount,
                   'FM999G999G999G990'
               );

    END format_rwf;


END reg_util_pkg;
/

SHOW ERRORS PACKAGE BODY reg_util_pkg;


-- =========================================================
-- END OF PHASE 2
-- =========================================================
