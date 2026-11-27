/*
PACKAGE : reg_util_pkg
Purpose : Shared read-only utility functions with overloading (R3, R5, R6, R10)
Public  : letter_grade, round_score, student_name (2 versions),
          seats_left (2 versions), format_rwf
Author  : Eric Kayihura  ID: 29719
*/
CREATE OR REPLACE PACKAGE reg_util_pkg IS

    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;

    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    /*
    Overloading Resolution: Oracle matches calls by argument count and data types
    (e.g., NUMBER vs. VARCHAR2, or 1 vs. 2 parameters). Two versions taking a
    single NUMBER would cause PLS-00307 (ambiguous call) because the compiler
    could not distinguish which routine to invoke.
    */

    -- Purpose: Convert numeric score to letter grade (R6); NULL if input is NULL
    -- Params : p_score (IN)
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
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

    -- Purpose: Round score to nearest 0.5 step (R5)
    -- Params : p_score (IN)
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
    END round_score;

    -- Purpose: Fetch student full name by ID, or 'Unknown student'
    -- Params : p_student_id (IN)
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO v_first, v_last
        FROM students
        WHERE student_id = p_student_id;

        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- Purpose: Format trimmed, proper-cased name from first and last name
    -- Params : p_first_name (IN), p_last_name (IN)
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name) || ' ' || TRIM(p_last_name));
    END student_name;

    -- Purpose: Return remaining seats for course ID (R3); NULL if not found
    -- Params : p_course_id (IN)
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max_students courses.max_students%TYPE;
        v_active_cnt   NUMBER;
    BEGIN
        SELECT max_students
        INTO v_max_students
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_active_cnt
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = reg_constants_pkg.c_status_active;

        RETURN v_max_students - v_active_cnt;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Purpose: Return remaining seats by course code; delegates to ID version (R3)
    -- Params : p_course_code (IN)
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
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

    -- Purpose: Format numeric amount as 'RWF X,XXX,XXX' (R10)
    -- Params : p_amount (IN)
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN 'RWF ' || TRIM(TO_CHAR(p_amount, 'FM999,999,999,990'));
    END format_rwf;

END reg_util_pkg;
/

-- Verification
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_UTIL_PKG'
ORDER BY object_type;

SELECT e.enrollment_id,
       reg_util_pkg.student_name(s.student_id) AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
       e.score AS raw_score,
       reg_util_pkg.round_score(87.3) AS sample_rounded,
       reg_util_pkg.letter_grade(e.score) AS letter_grade,
       reg_util_pkg.format_rwf(1500000) AS formatted_rwf
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c  ON e.course_id = c.course_id
WHERE ROWNUM <= 5
ORDER BY e.enrollment_id;