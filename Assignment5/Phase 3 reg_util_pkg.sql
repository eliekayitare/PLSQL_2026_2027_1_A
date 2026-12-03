-- ===========================================
-- PACKAGE: reg_util_pkg
-- Purpose: Reusable utility functions
-- ===========================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Convert a score into a letter grade
    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    -- Round a score to the nearest 0.5
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;

    -- Get student name using student ID
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    -- Get student name using first and last names
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2;

    -- Calculate available seats using course ID
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    -- Calculate available seats using course code
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    -- Format an amount in RWF
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/


-- ===========================================
-- PACKAGE BODY: reg_util_pkg
-- Purpose: Implement reusable utility functions
-- ===========================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- 1. Convert score into a letter grade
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


    -- 2. Round score to nearest 0.5
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_round_step
        ) * reg_constants_pkg.c_round_step;
    END round_score;


    -- 3. Get student name using student ID
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_name VARCHAR2(150);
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


    -- 4. Get student name using first and last names
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name || ' ' || p_last_name));
    END student_name;


    -- 5. Calculate available seats using course ID
    FUNCTION seats_left(
        p_course_id IN NUMBER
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
          AND status = reg_constants_pkg.c_enrollment_active;

        RETURN v_max_students - v_enrolled;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- 6. Calculate available seats using course code
    -- This version calls the course ID version.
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


    -- 7. Format amount in RWF
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN 'RWF ' || TO_CHAR(
            p_amount,
            'FM999,999,999,999,990'
        );
    END format_rwf;


    /*
      OVERLOADING:
      Oracle identifies the function version using the
      number and data types of its parameters.

      student_name has either one NUMBER parameter or
      two VARCHAR2 parameters.

      seats_left has either one NUMBER parameter or
      one VARCHAR2 parameter.

      Two versions with identical parameter types
      would not be distinguishable by Oracle.
    */

END reg_util_pkg;
/


SELECT
    s.student_id,
    reg_util_pkg.student_name(s.student_id) AS student_name,
    reg_util_pkg.letter_grade(e.score) AS letter_grade,
    reg_util_pkg.round_score(e.score) AS rounded_score,
    reg_util_pkg.seats_left(c.course_id) AS available_seats,
    reg_util_pkg.format_rwf(150000) AS tuition
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE ROWNUM <= 10;