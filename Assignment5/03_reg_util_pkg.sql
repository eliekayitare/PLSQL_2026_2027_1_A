-- phase 2: reg_util_pkg
-- Purpose: Centralizes shared helper functions including score, rounding (R5), letter-grade conversion (R6), student name
-- formatting, seat availability checks, and RWF currency formatting into a single reusable utility package. 
-- Public: letter_grade, round_score, student_name (2 versions), seats_left (2 versions), format_rwf
-- Names: Ntwari Bukombe Fiston 
-- Student_id: 29703
CREATE OR REPLACE PACKAGE reg_util_pkg AS
FUNCTION letter_grade (p_score NUMBER) RETURN VARCHAR2;
FUNCTION round_score  (p_score NUMBER) RETURN NUMBER;
-- OVERLOADING: Oracle chooses the version at compile time from the number,
-- order and datatype family of the ACTUAL parameters of the call.
-- Two versions that both take ONE NUMBER parameter would have the same signature. 
-- Different parameter names or a different RETURN type do not make
-- a signature different, so Oracle could not decide which one to run
FUNCTION student_name (p_student_id NUMBER) RETURN VARCHAR2;
FUNCTION student_name (p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2;
FUNCTION seats_left (p_course_id NUMBER) RETURN NUMBER;
FUNCTION seats_left (p_course_code VARCHAR2) RETURN NUMBER;
FUNCTION format_rwf (p_amount NUMBER) RETURN VARCHAR2;
END;
/
SHOW ERRORS PACKAGE reg_util_pkg;

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS
-- letter_grade
-- Purpose: letter grade for a score
-- Parameters: p_score (IN). 
-- Rule: R6.
FUNCTION letter_grade (p_score NUMBER) RETURN VARCHAR2 IS
BEGIN
RETURN CASE
WHEN p_score IS NULL THEN NULL
WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
ELSE 'F'
END;
END;
-- round_score
-- Purpose: round a score to the nearest step (0.5). 
-- Parameters: p_score (IN)
-- Rule: R5.
FUNCTION round_score (p_score NUMBER) RETURN NUMBER IS
BEGIN
IF p_score IS NULL THEN
RETURN NULL;
END IF;
RETURN ROUND(p_score / reg_constants_pkg.c_score_step) * reg_constants_pkg.c_score_step;
END round_score;
-- student_name, version 1
-- Purpose: Retrieves formatted full name (first_name and last_name) by student_id.
-- Parameters: p_student_id (IN)
FUNCTION student_name (p_student_id NUMBER) RETURN VARCHAR2 IS
v_first students.first_name%TYPE;
v_last  students.last_name%TYPE;
BEGIN
SELECT first_name, last_name INTO v_first, v_last FROM students WHERE student_id = p_student_id;
RETURN student_name(v_first, v_last);
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'Unknown student';
END;
-- student_name, version 2
-- Purpose: Same format built from two text parts, trimmed, proper case.
-- Parameters: p_first_name (IN), p_last_name (IN).
FUNCTION student_name (p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2 IS
BEGIN
RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
END student_name;
-- seats_left, version 1
-- Purpose: max_students minus Active enrollments; NULL if no such course.
-- Parameters: p_course_id (IN)
-- Rule: R3.
FUNCTION seats_left (p_course_id NUMBER) RETURN NUMBER IS
v_max   courses.max_students%TYPE;
v_taken NUMBER;
BEGIN
SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
SELECT COUNT(*) INTO v_taken FROM enrollments WHERE course_id = p_course_id
AND status = reg_constants_pkg.c_status_active;
RETURN v_max - v_taken;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END;
-- seats_left, version 2
-- Purpose: Same result found by course code; delegates to version 1.
-- Parameters: p_course_code (IN)
-- Rule: R3.
FUNCTION seats_left (p_course_code VARCHAR2) RETURN NUMBER IS
v_course_id courses.course_id%TYPE;
BEGIN
SELECT course_id INTO v_course_id FROM courses WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
RETURN seats_left(v_course_id); -- NUMBER argument (version 1)
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END;
-- format_rwf
-- Purpose: Amount as text, e.g. 'RWF 1,500,000'.
-- Parameters: p_amount (IN)parameter
-- Rule: R10 formatting.
FUNCTION format_rwf (p_amount NUMBER) RETURN VARCHAR2 IS
BEGIN
RETURN reg_constants_pkg.c_currency_prefix || TO_CHAR(NVL(p_amount, 0), 'FM999,999,999,999,990');
END format_rwf;
END;


/
SHOW ERRORS PACKAGE BODY reg_util_pkg;
-- Proof that every function works inside SELECT (real rows)
SET LINESIZE 250;
COLUMN name_v1 FORMAT A22;
COLUMN name_v2 FORMAT A22;
COLUMN tuition FORMAT A16;
SELECT e.enrollment_id, reg_util_pkg.student_name(s.student_id) AS name_v1,
reg_util_pkg.student_name(s.first_name, s.last_name) AS name_v2, e.score, reg_util_pkg.round_score(e.score)
AS rounded, reg_util_pkg.letter_grade(e.score) AS letter, c.course_code, reg_util_pkg.seats_left(c.course_id)
AS seats_by_id, reg_util_pkg.seats_left(c.course_code) AS seats_by_code, reg_util_pkg.format_rwf(1500000) AS tuition
FROM enrollments e JOIN students s ON s.student_id = e.student_id JOIN courses  c ON c.course_id = e.course_id
WHERE ROWNUM <= 10;

