
-- =========================================================
-- INSY 8311 - ASSIGNMENT 4
-- THE AUCA REGISTRAR MODULE
-- FILE: 02_functions.sql
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

SET SERVEROUTPUT ON;

-- =========================================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score into a letter grade.
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL.
-- Rules   : R6
-- Author  : Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
)
RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    ELSIF p_score >= 90 THEN
        RETURN 'A';
    ELSIF p_score >= 80 THEN
        RETURN 'B';
    ELSIF p_score >= 70 THEN
        RETURN 'C';
    ELSIF p_score >= 60 THEN
        RETURN 'D';
    ELSE
        RETURN 'F';
    END IF;
END;
/

-- =========================================================
-- FUNCTION: fn_student_name
-- Purpose : Returns the first and last name of a student.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 containing the student's full name,
--           or 'Unknown student' when the ID does not exist.
-- Rules   : None (lookup helper function).
-- Author  : Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_name VARCHAR2(200);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_student_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_student_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

-- =========================================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates the remaining seats in a course.
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER representing available seats,
--           or NULL when the course does not exist.
-- Rules   : R3
-- Author  : Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_seats_left NUMBER;
BEGIN
    SELECT
        c.max_students -
        (
            SELECT COUNT(*)
            FROM enrollments e
            WHERE e.course_id = c.course_id
              AND e.status = 'Active'
        )
    INTO v_seats_left
    FROM courses c
    WHERE c.course_id = p_course_id;

    RETURN v_seats_left;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- =========================================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates the average of a student's graded
--           course scores.
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimal places,
--           or NULL when no courses have been graded.
-- Rules   : R7
-- Author  : Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
)
RETURN NUMBER
IS
    v_average NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
    INTO v_average
    FROM enrollments
    WHERE student_id = p_student_id
      AND score IS NOT NULL;

    RETURN v_average;
END;
/

-- =========================================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student is allowed to enroll
--           in a particular course.
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 containing 'OK' or the first failed
--           enrollment rule.
-- Rules   : R1, R2, R3 and R4.
-- Author  : Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_status students.status%TYPE;
    v_student_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_number VARCHAR2(20);
    v_duplicate_count NUMBER;
    v_available_seats NUMBER;
BEGIN
    -- Check whether the student exists.
    BEGIN
        SELECT status, gpa
        INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Rule R1: Only Active students may enroll.
    IF v_student_status <> 'Active' OR v_student_status IS NULL THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check whether the course exists.
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Rule R2: Prevent duplicate enrollment.
    SELECT COUNT(*)
    INTO v_duplicate_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_duplicate_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Rule R3: Check the available course capacity.
    -- Reuse fn_seats_left instead of duplicating its logic.
    v_available_seats := fn_seats_left(p_course_id);

    IF v_available_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Rule R4: Courses at the 500 level require GPA >= 3.0.
    -- Extract the numeric portion of the course code.
    v_course_number := REGEXP_SUBSTR(v_course_code, '[0-9]+');

    IF SUBSTR(v_course_number, 1, 1) = '5' THEN
        IF NVL(v_student_gpa, 0) < 3.0 THEN
            RETURN 'GPA TOO LOW';
        END IF;
    END IF;

    -- All enrollment checks have passed.
    RETURN 'OK';
END;
/

-- =========================================================
-- PHASE 1 TEST: VERIFY ALL FIVE FUNCTIONS
-- Purpose: Calls each function from SQL using real records.
-- =========================================================

-- Test 1: Letter grade function.
SELECT
    87.3 AS test_score,
    fn_letter_grade(87.3) AS letter_grade
FROM dual;

-- Test 2: Student name and average functions.
SELECT
    student_id,
    fn_student_name(student_id) AS student_name,
    fn_student_average(student_id) AS average_score
FROM (
    SELECT student_id
    FROM students
    WHERE ROWNUM <= 5
)
ORDER BY student_id;

-- Test 3: Seats left function.
SELECT
    course_id,
    course_code,
    course_name,
    fn_seats_left(course_id) AS seats_left
FROM courses
ORDER BY course_id;

-- Test 4: Enrollment eligibility function.
SELECT
    s.student_id,
    c.course_id,
    c.course_code,
    fn_can_enroll(s.student_id, c.course_id) AS enrollment_result
FROM
    (SELECT student_id FROM students WHERE ROWNUM = 1) s
CROSS JOIN
    (SELECT course_id, course_code
     FROM courses
     WHERE ROWNUM = 1) c;

-- =========================================================
-- END OF FILE 02_FUNCTIONS.SQL
-- =========================================================
