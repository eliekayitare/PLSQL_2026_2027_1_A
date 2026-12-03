--------------------------------------------------------------------------------
//PACKAGE: reg_util_pkg
// Purpose: Pure helper functions and overloaded utilities callable from SQL
 //Public   : letter_grade, round_score, student_name (2 versions),seats_left (2 versions), format_rwf
//Author   : Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

CREATE OR REPLACE PACKAGE reg_util_pkg AS
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name(p_student_id IN students.student_id%TYPE) RETURN VARCHAR2;
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(p_course_id IN courses.course_id%TYPE) RETURN NUMBER;
    FUNCTION seats_left(p_course_code IN courses.course_code%TYPE) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    */

    -- Purpose: Convert numeric score to letter grade using constants (R6)
    -- Params : p_score IN NUMBER
    -- Rules  : R6
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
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

    -- Purpose: Round a score to nearest c_round_step (0.5) (R5)
    -- Params : p_score IN NUMBER
    -- Rules  : R5
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
        v_factor NUMBER := 1 / reg_constants_pkg.c_round_step;
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score * v_factor) / v_factor;
    END round_score;

    -- Purpose: Return student full name by student_id or 'Unknown student'
    -- Params : p_student_id IN students.student_id%TYPE
    -- Rules  : None
    FUNCTION student_name(p_student_id IN students.student_id%TYPE) RETURN VARCHAR2 IS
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

    //Purpose: Build trimmed proper-case full name from first and last name
    //Params : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    // Rules  : None
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
    END student_name;

    //Purpose: Return remaining seats (max_students - Active enrollments) by course_id
    //Params : p_course_id IN courses.course_id%TYPE
    // Rules  : R3

    FUNCTION seats_left(p_course_id IN courses.course_id%TYPE) RETURN NUMBER IS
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

    -- Purpose: Return remaining seats by course_code via seats_left(course_id)
    -- Params : p_course_code IN courses.course_code%TYPE
    -- Rules  : R3
    FUNCTION seats_left(p_course_code IN courses.course_code%TYPE) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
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

    -- Purpose: Format numeric amount as 'RWF <amount>' with thousands separator
    -- Params : p_amount IN NUMBER
    -- Rules  : R10
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN 'RWF ' || TRIM(TO_CHAR(p_amount, '999,999,999,990'));
    END format_rwf;
END reg_util_pkg;
/

SELECT
    s.student_id,
    reg_util_pkg.student_name(s.student_id) AS name_by_id,
    reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts,
    c.course_code,
    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
    e.score,
    reg_util_pkg.round_score(e.score) AS rounded_score,
    reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS calc_grade,
    reg_util_pkg.format_rwf(c.credits * 150000) AS sample_formatted_amt
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE ROWNUM <= 5;