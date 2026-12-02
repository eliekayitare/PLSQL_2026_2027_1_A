-- =====================================================
-- Project : Registrar Module 2.0 - Assignment 5
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Phase   : 2 - REG_UTIL_PKG
-- Author  : Alaa Balhusn
-- ID      : 28530
-- =====================================================


-- =====================================================
-- PACKAGE SPECIFICATION
-- Purpose: Declare public utility functions.
-- =====================================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;

    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

-- =====================================================
-- PACKAGE BODY
-- Purpose: Implement public utility functions.
-- =====================================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- -------------------------------------------------
    -- 1. LETTER_GRADE
    -- Returns the letter grade according to R6.
    -- -------------------------------------------------

    FUNCTION letter_grade(
        p_score IN NUMBER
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


    -- -------------------------------------------------
    -- 2. ROUND_SCORE
    -- Rounds the score to the nearest 0.5.
    -- -------------------------------------------------

    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_rounding_step
        ) * reg_constants_pkg.c_rounding_step;

    END round_score;


    -- -------------------------------------------------
    -- 3. STUDENT_NAME (VERSION 1)
    -- Finds student name using student ID.
    -- -------------------------------------------------

    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_name VARCHAR2(200);
    BEGIN
        SELECT INITCAP(TRIM(first_name)) || ' ' ||
               INITCAP(TRIM(last_name))
        INTO v_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN TRIM(v_name);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';

    END student_name;


    -- -------------------------------------------------
    -- 4. STUDENT_NAME (VERSION 2)
    -- Builds student name using two parameters.
    -- -------------------------------------------------

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN TRIM(
            INITCAP(TRIM(p_first_name)) || ' ' ||
            INITCAP(TRIM(p_last_name))
        );

    END student_name;


    -- -------------------------------------------------
    -- 5. SEATS_LEFT (VERSION 1)
    -- Calculates available seats using course ID.
    -- -------------------------------------------------

    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_seats NUMBER;
    BEGIN
        SELECT
            c.max_students - (
                SELECT COUNT(*)
                FROM enrollments e
                WHERE e.course_id = c.course_id
                AND e.status =
                    reg_constants_pkg.c_enrollment_active
            )
        INTO v_seats
        FROM courses c
        WHERE c.course_id = p_course_id;

        RETURN v_seats;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;

    END seats_left;


    -- -------------------------------------------------
    -- 6. SEATS_LEFT (VERSION 2)
    -- Finds course using course code.
    -- Calls version 1 to avoid repeating calculation.
    -- -------------------------------------------------

    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER
    IS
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


    -- -------------------------------------------------
    -- 7. FORMAT_RWF
    -- Formats an amount as RWF currency.
    -- -------------------------------------------------

    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' ||
            TO_CHAR(
                p_amount,
                'FM999G999G999G990',
                'NLS_NUMERIC_CHARACTERS = ''.,'''
            );

    END format_rwf;


END reg_util_pkg;
/

-- =====================================================
-- OVERLOADING EXPLANATION
--
-- Oracle identifies overloaded functions using their
-- parameter count, parameter types and order.
--
-- student_name(NUMBER) uses the student ID version.
-- student_name(VARCHAR2, VARCHAR2) uses the name version.
--
-- seats_left(NUMBER) uses the course ID version.
-- seats_left(VARCHAR2) uses the course code version.
--
-- Two functions with identical parameter signatures
-- cannot be overloaded because Oracle cannot distinguish
-- which function should execute.
-- =====================================================


-- =====================================================
-- VERIFICATION 1: PACKAGE STATUS
-- =====================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REG_UTIL_PKG'
ORDER BY OBJECT_TYPE;


-- =====================================================
-- VERIFICATION 2: COMPILATION ERRORS
-- =====================================================

SELECT
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'REG_UTIL_PKG'
ORDER BY SEQUENCE;


-- =====================================================
-- VERIFICATION 3: TEST ALL FUNCTIONS
-- =====================================================

SELECT
    s.student_id,

    reg_util_pkg.letter_grade(e.score)
        AS LETTER_GRADE,

    reg_util_pkg.round_score(e.score)
        AS ROUNDED_SCORE,

    reg_util_pkg.student_name(s.student_id)
        AS NAME_BY_ID,

    reg_util_pkg.student_name(
        s.first_name,
        s.last_name
    ) AS NAME_BY_PARTS,

    reg_util_pkg.seats_left(c.course_id)
        AS SEATS_BY_ID,

    reg_util_pkg.seats_left(c.course_code)
        AS SEATS_BY_CODE,

    reg_util_pkg.format_rwf(c.credits)
        AS FORMATTED_AMOUNT

FROM students s

JOIN enrollments e
    ON s.student_id = e.student_id

JOIN courses c
    ON e.course_id = c.course_id

WHERE ROWNUM <= 10;
-- =====================================================
-- END OF PHASE 2
-- =====================================================
