
-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================

SET SERVEROUTPUT ON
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
---TESTING---
SELECT
    fn_letter_grade(95) AS score_95,
    fn_letter_grade(85) AS score_85,
    fn_letter_grade(75) AS score_75,
    fn_letter_grade(65) AS score_65,
    fn_letter_grade(50) AS score_50,
    fn_letter_grade(NULL) AS null_score
FROM dual;

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns the student's first and last name
-- Params  : p_student_id IN NUMBER
-- Returns : VARCHAR2 (full name or Unknown student)
-- Rules   : None
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_full_name VARCHAR2(200);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_full_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_full_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/
---TESTING---
SELECT
    fn_student_name(1010) AS existing_student,
    fn_student_name(9999) AS missing_student
FROM dual;

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates the remaining seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER, or NULL if course does not exist
-- Rules   : R3
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_active_count NUMBER;
BEGIN
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_active_count
    FROM enrollments
    WHERE course_id = p_course_id
    AND status = 'Active';

    RETURN v_max_students - v_active_count;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/
---TESTING----
SELECT
    course_id,
    course_code,
    max_students,
    fn_seats_left(course_id) AS seats_left
FROM courses;

SELECT fn_seats_left(9999) AS seats_left
FROM dual;


-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates the average of graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER, or NULL if nothing is graded
-- Rules   : R7
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================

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
---TESTING---
SELECT
    student_id,
    fn_student_average(student_id) AS average_score
FROM students;

SELECT fn_student_average(9999) AS average_score
FROM dual;

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll
-- Params  : p_student_id IN, p_course_id IN
-- Returns : VARCHAR2 (OK or rejection reason)
-- Rules   : R1, R2, R3, R4
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_course_code courses.course_code%TYPE;
    v_gpa students.gpa%TYPE;
BEGIN
    -- Check whether student exists
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Check student status
    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check whether course exists
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Check duplicate enrollment
    DECLARE
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
        AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;
    END;

    -- Check available seats
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check GPA for 500-level courses
    IF SUBSTR(v_course_code, 3, 1) = '5'
       AND v_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/
---TESTING---
SELECT
    fn_can_enroll(1010, 103) AS test_1,
    fn_can_enroll(1001, 101) AS test_2,
    fn_can_enroll(9999, 101) AS test_3,
    fn_can_enroll(1030, 999) AS test_4
FROM dual;



