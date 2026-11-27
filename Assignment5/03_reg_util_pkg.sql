-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Shared read-only helper functions
--           used by registrar_pkg and report_pkg.
--           All functions are callable from SQL.
-- Public  : letter_grade, round_score,
--           student_name (overloaded x2),
--           seats_left (overloaded x2),
--           student_average, format_rwf,
--           can_enroll
-- Author  : Melissa | ID: 28478
-- ===========================================
-- NOTE ON OVERLOADING:
-- Oracle resolves which version of student_name
-- or seats_left to call by looking at the data
-- type of the argument passed.
--   student_name(NUMBER)  → looks up by student_id
--   student_name(VARCHAR2) → looks up by first+last name pattern
--   seats_left(NUMBER)    → uses course_id
--   seats_left(VARCHAR2)  → uses course_code
-- Two versions that BOTH take a single NUMBER
-- would not work because Oracle cannot distinguish
-- them at compile time — the parameter types are
-- identical, so the call is ambiguous.
-- ===========================================

-- ── Specification ───────────────────────────────
CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Converts a numeric score to a letter grade (R6)
    -- Returns NULL when p_score is NULL
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    -- Rounds a score to the nearest 0.5 (R5)
    -- Returns NULL when p_score is NULL
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    -- Returns full name by student_id;
    -- 'Unknown student' if not found
    FUNCTION student_name(p_student_id IN students.student_id%TYPE)
        RETURN VARCHAR2;

    -- Returns full name by name pattern (VARCHAR2 overload)
    FUNCTION student_name(p_name_pattern IN VARCHAR2)
        RETURN VARCHAR2;

    -- Returns seats left for a course by course_id (R3)
    -- NULL if course does not exist
    FUNCTION seats_left(p_course_id IN courses.course_id%TYPE)
        RETURN NUMBER;

    -- Returns seats left for a course by course_code (VARCHAR2 overload)
    FUNCTION seats_left(p_course_code IN VARCHAR2)
        RETURN NUMBER;

    -- Returns average of a student's graded scores, 2 dp
    -- NULL if no graded enrollments
    FUNCTION student_average(p_student_id IN students.student_id%TYPE)
        RETURN NUMBER;

    -- Formats a number as 'RWF 999,999'
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;

    -- Returns 'OK' or the first failing rule (R1-R4)
    -- Used internally by registrar_pkg but also public
    -- so report_pkg can call it
    FUNCTION can_enroll(
        p_student_id IN students.student_id%TYPE,
        p_course_id  IN courses.course_id%TYPE
    ) RETURN VARCHAR2;

END reg_util_pkg;
/


-- ── Body ────────────────────────────────────────
CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- -------------------------------------------
    -- FUNCTION: letter_grade
    -- Purpose : converts score to letter grade
    -- Params  : p_score IN NUMBER
    -- Returns : VARCHAR2 (A/B/C/D/F) or NULL
    -- Rules   : R6
    -- -------------------------------------------
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a THEN RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b THEN RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c THEN RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d THEN RETURN 'D';
        ELSE RETURN 'F';
        END IF;
    END;


    -- -------------------------------------------
    -- FUNCTION: round_score
    -- Purpose : rounds to nearest 0.5
    -- Params  : p_score IN NUMBER
    -- Returns : NUMBER or NULL
    -- Rules   : R5
    -- -------------------------------------------
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN RETURN NULL; END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_round_step)
               * reg_constants_pkg.c_round_step;
    END;


    -- -------------------------------------------
    -- FUNCTION: student_name (by student_id)
    -- Purpose : returns full name by ID
    -- Params  : p_student_id IN NUMBER
    -- Returns : VARCHAR2 or 'Unknown student'
    -- -------------------------------------------
    FUNCTION student_name(p_student_id IN students.student_id%TYPE)
        RETURN VARCHAR2 IS
        v_name VARCHAR2(100);
    BEGIN
        SELECT first_name || ' ' || last_name
          INTO v_name
          FROM students
         WHERE student_id = p_student_id;
        RETURN v_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
    END;


    -- -------------------------------------------
    -- FUNCTION: student_name (by name pattern)
    -- Purpose : returns full name by LIKE pattern
    -- Params  : p_name_pattern IN VARCHAR2
    -- Returns : VARCHAR2 or 'Unknown student'
    -- -------------------------------------------
    FUNCTION student_name(p_name_pattern IN VARCHAR2)
        RETURN VARCHAR2 IS
        v_name VARCHAR2(100);
    BEGIN
        SELECT first_name || ' ' || last_name
          INTO v_name
          FROM students
         WHERE UPPER(first_name || ' ' || last_name)
               LIKE '%' || UPPER(p_name_pattern) || '%'
           AND ROWNUM = 1;
        RETURN v_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
    END;


    -- -------------------------------------------
    -- FUNCTION: seats_left (by course_id)
    -- Purpose : max_students minus active enrollments
    -- Params  : p_course_id IN NUMBER
    -- Returns : NUMBER or NULL
    -- Rules   : R3
    -- -------------------------------------------
    FUNCTION seats_left(p_course_id IN courses.course_id%TYPE)
        RETURN NUMBER IS
        v_max    courses.max_students%TYPE;
        v_active NUMBER;
    BEGIN
        SELECT max_students INTO v_max
          FROM courses WHERE course_id = p_course_id;

        SELECT COUNT(*) INTO v_active
          FROM enrollments
         WHERE course_id = p_course_id
           AND status    = reg_constants_pkg.c_status_active;

        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END;


    -- -------------------------------------------
    -- FUNCTION: seats_left (by course_code)
    -- Purpose : looks up course_id then delegates
    -- Params  : p_course_code IN VARCHAR2
    -- Returns : NUMBER or NULL
    -- Rules   : R3
    -- -------------------------------------------
    FUNCTION seats_left(p_course_code IN VARCHAR2)
        RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id INTO v_course_id
          FROM courses WHERE course_code = p_course_code;
        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END;


    -- -------------------------------------------
    -- FUNCTION: student_average
    -- Purpose : average of graded scores, 2 dp
    -- Params  : p_student_id IN NUMBER
    -- Returns : NUMBER or NULL
    -- -------------------------------------------
    FUNCTION student_average(p_student_id IN students.student_id%TYPE)
        RETURN NUMBER IS
        v_avg NUMBER;
    BEGIN
        SELECT ROUND(AVG(score), 2)
          INTO v_avg
          FROM enrollments
         WHERE student_id = p_student_id
           AND score IS NOT NULL;
        RETURN v_avg;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END;


    -- -------------------------------------------
    -- FUNCTION: format_rwf
    -- Purpose : formats a number as 'RWF 999,999'
    -- Params  : p_amount IN NUMBER
    -- Returns : VARCHAR2
    -- -------------------------------------------
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN 'RWF ' || TO_CHAR(p_amount, '999,999,999');
    END;


    -- -------------------------------------------
    -- FUNCTION: can_enroll
    -- Purpose : checks all enrollment rules
    -- Params  : p_student_id IN NUMBER
    --           p_course_id  IN NUMBER
    -- Returns : 'OK' or first failing rule
    -- Rules   : R1, R2, R3, R4
    -- -------------------------------------------
    FUNCTION can_enroll(
        p_student_id IN students.student_id%TYPE,
        p_course_id  IN courses.course_id%TYPE
    ) RETURN VARCHAR2 IS
        v_exists      NUMBER;
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_num_part    VARCHAR2(10);
    BEGIN
        -- R1: student must exist
        SELECT COUNT(*) INTO v_exists
          FROM students WHERE student_id = p_student_id;
        IF v_exists = 0 THEN RETURN 'STUDENT NOT FOUND'; END IF;

        -- R1: student must be Active
        SELECT status, gpa INTO v_status, v_gpa
          FROM students WHERE student_id = p_student_id;
        IF v_status <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- R2: course must exist
        SELECT COUNT(*) INTO v_exists
          FROM courses WHERE course_id = p_course_id;
        IF v_exists = 0 THEN RETURN 'COURSE NOT FOUND'; END IF;

        -- R2: not already enrolled
        SELECT COUNT(*) INTO v_exists
          FROM enrollments
         WHERE student_id = p_student_id
           AND course_id  = p_course_id
           AND status     = reg_constants_pkg.c_status_active;
        IF v_exists > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;

        -- R3: seats must be available
        IF seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- R4: 500-level courses need GPA >= 3.0
        SELECT course_code INTO v_course_code
          FROM courses WHERE course_id = p_course_id;
        v_num_part := REGEXP_REPLACE(v_course_code, '[^0-9]', '');
        IF SUBSTR(v_num_part, 1, 1) = '5' THEN
            IF NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_min_500 THEN
                RETURN 'GPA TOO LOW';
            END IF;
        END IF;

        RETURN 'OK';
    END;

END reg_util_pkg;
/


-- ── Prove every function works in a SELECT ──────
PROMPT === reg_util_pkg: letter_grade test ===
SELECT reg_util_pkg.letter_grade(92)   AS grade_92,
       reg_util_pkg.letter_grade(78)   AS grade_78,
       reg_util_pkg.letter_grade(55)   AS grade_55,
       reg_util_pkg.letter_grade(NULL) AS grade_null
FROM dual;

PROMPT === reg_util_pkg: round_score test ===
SELECT reg_util_pkg.round_score(87.3) AS rounded_87_3,
       reg_util_pkg.round_score(91.2) AS rounded_91_2,
       reg_util_pkg.round_score(60.0) AS rounded_60
FROM dual;

PROMPT === reg_util_pkg: student_name test (by ID and by pattern) ===
SELECT student_id,
       reg_util_pkg.student_name(student_id) AS name_by_id
  FROM students WHERE student_id IN (1001, 1010, 9999);

PROMPT === reg_util_pkg: seats_left test (by ID and by code) ===
SELECT course_id, course_code,
       reg_util_pkg.seats_left(course_id)   AS seats_by_id,
       reg_util_pkg.seats_left(course_code) AS seats_by_code
  FROM courses WHERE course_id IN (101, 103, 115);

PROMPT === reg_util_pkg: student_average test ===
SELECT student_id,
       reg_util_pkg.student_average(student_id) AS avg_score
  FROM students WHERE student_id IN (1001, 1002, 1003);

PROMPT === reg_util_pkg: format_rwf test ===
SELECT reg_util_pkg.format_rwf(450000)  AS fmt_450k,
       reg_util_pkg.format_rwf(1500000) AS fmt_1_5m
FROM dual;

PROMPT === reg_util_pkg: can_enroll test ===
SELECT reg_util_pkg.can_enroll(1010, 103) AS result_1010_103,
       reg_util_pkg.can_enroll(1001, 101) AS result_already,
       reg_util_pkg.can_enroll(9999, 101) AS result_no_student
FROM dual;
