
-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Provides reusable functions for
--           names, grades, seats and money.
-- Public : letter_grade, round_score,
--          student_name (2 versions),
--          seats_left (2 versions), format_rwf
-- Author : Mutangana Joseph | ID: 29061
-- ===========================================

-- PACKAGE SPECIFICATION

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Returns the letter grade for a score.
    FUNCTION letter_grade(p_score IN NUMBER)
    RETURN VARCHAR2;

    -- Rounds a score to the nearest 0.5.
    FUNCTION round_score(p_score IN NUMBER)
    RETURN NUMBER;

    -- Returns a student's full name using student ID.
    FUNCTION student_name(p_student_id IN NUMBER)
    RETURN VARCHAR2;

    -- Returns a full name using first and last name.
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    )
    RETURN VARCHAR2;

    -- Returns available seats using course ID.
    FUNCTION seats_left(p_course_id IN NUMBER)
    RETURN NUMBER;

    -- Returns available seats using course code.
    FUNCTION seats_left(p_course_code IN VARCHAR2)
    RETURN NUMBER;

    -- Formats an amount in Rwandan francs.
    FUNCTION format_rwf(p_amount IN NUMBER)
    RETURN VARCHAR2;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg;


-- ===========================================
-- PACKAGE BODY : reg_util_pkg
-- Contains the implementation of the functions.
-- ===========================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- ---------------------------------------
    -- FUNCTION: letter_grade
    -- Purpose : Returns the letter grade.
    -- Params  : p_score - student's score.
    -- Rules   : Uses grade boundaries from
    --           reg_constants_pkg (R6).
    -- ---------------------------------------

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


    -- ---------------------------------------
    -- FUNCTION: round_score
    -- Purpose : Rounds a score to nearest 0.5.
    -- Params  : p_score - score to round.
    -- Rules   : Score must be between 0 and 100
    --           (R5).
    -- ---------------------------------------

    FUNCTION round_score(p_score IN NUMBER)
    RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_score_rounding_step
        ) * reg_constants_pkg.c_score_rounding_step;

    END round_score;


    -- ---------------------------------------
    -- FUNCTION: student_name
    -- Purpose : Gets a student's full name.
    -- Params  : p_student_id - student ID.
    -- Rules   : Returns NULL if student
    --           does not exist.
    -- ---------------------------------------

    FUNCTION student_name(p_student_id IN NUMBER)
    RETURN VARCHAR2
    IS
        v_name VARCHAR2(100);
    BEGIN
        SELECT first_name || ' ' || last_name
        INTO v_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN v_name;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END student_name;


    -- ---------------------------------------
    -- FUNCTION: student_name
    -- Purpose : Combines first and last name.
    -- Params  : p_first_name, p_last_name.
    -- Rules   : Does not access database data.
    -- ---------------------------------------

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    )
    RETURN VARCHAR2
    IS
    BEGIN
        RETURN TRIM(p_first_name || ' ' || p_last_name);
    END student_name;


    -- ---------------------------------------
    -- FUNCTION: seats_left
    -- Purpose : Calculates available seats.
    -- Params  : p_course_id - course ID.
    -- Rules   : Counts only Active enrollments
    --           (R3).
    -- ---------------------------------------

    FUNCTION seats_left(p_course_id IN NUMBER)
    RETURN NUMBER
    IS
        v_seats_left NUMBER;
    BEGIN
        SELECT c.max_students -
               (SELECT COUNT(*)
                FROM enrollments e
                WHERE e.course_id = c.course_id
                AND e.status = reg_constants_pkg.c_enrollment_status_active)
        INTO v_seats_left
        FROM courses c
        WHERE c.course_id = p_course_id;

        RETURN GREATEST(v_seats_left, 0);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- ---------------------------------------
    -- FUNCTION: seats_left
    -- Purpose : Finds available seats by code.
    -- Params  : p_course_code - course code.
    -- Rules   : Calls the course ID version
    --           to avoid repeating calculation.
    -- ---------------------------------------

    FUNCTION seats_left(p_course_code IN VARCHAR2)
    RETURN NUMBER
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


    -- ---------------------------------------
    -- FUNCTION: format_rwf
    -- Purpose : Formats an amount in RWF.
    -- Params  : p_amount - amount to format.
    -- Rules   : Uses comma separators.
    -- ---------------------------------------

    FUNCTION format_rwf(p_amount IN NUMBER)
    RETURN VARCHAR2
    IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' || TO_CHAR(
            p_amount,
            'FM999G999G999G990',
            'NLS_NUMERIC_CHARACTERS = ''.,'''
        );
    END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE BODY reg_util_pkg;


-- ===========================================
-- CHECK PACKAGE STATUS
-- ===========================================

SELECT
    object_name,
    object_type,
    status
FROM USER_OBJECTS
WHERE object_name = 'REG_UTIL_PKG'
ORDER BY object_type;



-- ===========================================
-- TEST ALL PUBLIC FUNCTIONS IN ONE SELECT
-- ===========================================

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
