--Phase 2: reg_util_pkg, Shared Functions and Overloading
----- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Provides reusable functions for
--           names, grades, seats and money.
-- Public : letter_grade, round_score,
--          student_name (2 versions),
--          seats_left (2 versions), format_rwf
----author Gashemeza James  |20252SEN062
-----Package specification

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- change score to letter grade
    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    -- Rounding score to 0.5
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;

    --  using student ID
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    --  using first and last name
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2;

    --  seats using course id
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;
---function Seats
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    -- function of amount in rwf
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

----
------ PACKAGE body : reg_util_pkg
----===package body--====
--author:Gashemeza james |20252SEN062
CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- 1. FUNCTION: letter_grade
    -- Purpose: Convert score into letter grade
    -- Rule: R6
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



    -- 2. FUNCTION: round_score
    -- Purpose: Round score to nearest 0.5
    -- Rule: R5

    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN ROUND(
            p_score / reg_constants_pkg.c_rounding_step
        ) * reg_constants_pkg.c_rounding_step;

    END round_score;

    -- 3. FUNCTION: student_name (Version 1)
    -- Purpose: Find student name using student ID

    FUNCTION student_name(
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


    -- 4. FUNCTION: student_name (Version 2)
    -- Purpose: Build name using two parameters

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name))
               || ' ' ||
               INITCAP(TRIM(p_last_name));

    END student_name;


    -- ==========================================
    -- 5. FUNCTION: seats_left (Version 1)
    -- Purpose: Find available seats using course ID
    -- ==========================================

    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_seats NUMBER;
    BEGIN
        SELECT
            c.max_students -
            (
                SELECT COUNT(*)
                FROM enrollments e
                WHERE e.course_id = c.course_id
                AND e.status = reg_constants_pkg.c_enrollment_active
            )
        INTO v_seats
        FROM courses c
        WHERE c.course_id = p_course_id;

        RETURN v_seats;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;

    END seats_left;


    -- ==========================================
    -- 6. FUNCTION: seats_left (Version 2)
    -- Purpose: Find seats using course code
    -- ==========================================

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

        -- Reuse Version 1
        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;

    END seats_left;


    -- ==========================================
    -- 7. FUNCTION: format_rwf
    -- Purpose: Format amount as RWF currency
    -- ==========================================

    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN 'RWF ' ||
               TO_CHAR(
                   p_amount,
                   'FM999G999G999G999G990',
                   'NLS_NUMERIC_CHARACTERS='',.'''
               );

    END format_rwf;


END reg_util_pkg;
/

---- query that to run all functon together

SELECT
    s.student_id,

    reg_util_pkg.student_name(s.student_id)
        AS name_by_id,

    reg_util_pkg.student_name(
        s.first_name,
        s.last_name
    ) AS name_by_names,

    c.course_code,

    reg_util_pkg.seats_left(c.course_id)
        AS seats_by_id,

    reg_util_pkg.seats_left(c.course_code)
        AS seats_by_code,

    e.score,

    reg_util_pkg.round_score(e.score)
        AS rounded_score,

    reg_util_pkg.letter_grade(e.score)
        AS grade,

    reg_util_pkg.format_rwf(150000)
        AS formatted_amount

FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.score IS NOT NULL
AND e.status = 'Active'
AND ROWNUM = 1;