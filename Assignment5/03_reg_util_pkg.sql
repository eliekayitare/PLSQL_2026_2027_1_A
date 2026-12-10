-- PACKAGE : reg_util_pkg
-- Purpose : Read-only shared Registrar functions; all functions are SQL-callable.
-- Public  : letter_grade, round_score, student_name (2 overloads),
--           seats_left (2 overloads), format_rwf.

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
    -- PURPOSE: Map a score to its R6 letter. PARAMS: score IN. RULES: R6.
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a_min THEN RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b_min THEN RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c_min THEN RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d_min THEN RETURN 'D';
        ELSE RETURN 'F'; END IF;
    END letter_grade;

    -- PURPOSE: Round a score to the nearest configured half point. PARAMS: score IN. RULES: R5.
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN RETURN NULL; END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_score_round_step)
               * reg_constants_pkg.c_score_round_step;
    END round_score;

    -- PURPOSE: Look up a student's full name. PARAMS: student ID IN. RULES: no DML.
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_name VARCHAR2(400);
    BEGIN
        SELECT first_name || ' ' || last_name INTO v_name
        FROM students WHERE student_id = p_student_id;
        RETURN v_name;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
    END student_name;

    -- PURPOSE: Normalize a two-part name. PARAMS: first and last names IN. RULES: no DML.
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name) || ' ' || TRIM(p_last_name));
    END student_name;

    -- PURPOSE: Count remaining seats by ID. PARAMS: course ID IN. RULES: R3.
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_seats NUMBER;
    BEGIN
        SELECT c.max_students - COUNT(CASE WHEN e.status = reg_constants_pkg.c_enrollment_active THEN 1 END)
        INTO v_seats
        FROM courses c LEFT JOIN enrollments e ON e.course_id = c.course_id
        WHERE c.course_id = p_course_id
        GROUP BY c.max_students;
        RETURN v_seats;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
    END seats_left;

    -- PURPOSE: Resolve course code and delegate to the ID overload. PARAMS: course code IN. RULES: R3.
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
        RETURN seats_left(v_course_id);
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
    END seats_left;

    -- PURPOSE: Format an amount as RWF text. PARAMS: amount IN. RULES: R10 rate is applied by caller.
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN RETURN NULL; END IF;
        RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999G999G999G999G990',
                                 'NLS_NUMERIC_CHARACTERS=''.,''');
    END format_rwf;
END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg
SHOW ERRORS PACKAGE BODY reg_util_pkg

-- Oracle resolves overloads from argument count and datatype. A one-argument
-- NUMBER function and a one-argument VARCHAR2 function are distinct; two
-- one-argument NUMBER versions have identical signatures and cannot coexist.
PROMPT === SQL-callable utility checks on real rows ===
SELECT e.score, reg_util_pkg.letter_grade(e.score) AS letter_grade,
       reg_util_pkg.round_score(e.score) AS rounded_score,
       reg_util_pkg.student_name(e.student_id) AS student_name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS student_name_from_parts,
       reg_util_pkg.seats_left(e.course_id) AS seats_left,
       reg_util_pkg.seats_left(c.course_code) AS seats_left_by_code,
       reg_util_pkg.format_rwf(c.credits * reg_constants_pkg.c_tuition_per_credit) AS tuition_example
FROM enrollments e JOIN courses c ON c.course_id = e.course_id
JOIN students s ON s.student_id = e.student_id
WHERE ROWNUM <= 10;
SELECT reg_util_pkg.student_name('  jane ', ' DOE ') AS normalized_name FROM dual;
