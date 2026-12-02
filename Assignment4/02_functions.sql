
-- =========================================================
-- Assignment 4: AUCA Registrar Module
-- File: 02_functions.sql
-- Phase 1: Standalone Functions
-- =========================================================


-- ---------------------------------------------------------
-- Function 1: fn_letter_grade
-- Returns a letter grade based on a numeric score.
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
)
RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL THEN
        RETURN 'N/A';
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
END fn_letter_grade;
/

-- ---------------------------------------------------------
-- Function 2: fn_student_name
-- Returns the full name of a student.
-- ---------------------------------------------------------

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
END fn_student_name;
/

-- ---------------------------------------------------------
-- Function 3: fn_seats_left
-- Returns the number of seats remaining in a course.
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
BEGIN
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = p_course_id
      AND UPPER(status) = 'ACTIVE';

    RETURN GREATEST(v_max_students - v_enrolled, 0);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

-- ---------------------------------------------------------
-- Function 4: fn_student_average
-- Returns the student's average of recorded scores.
-- ---------------------------------------------------------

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
END fn_student_average;
/

-- ---------------------------------------------------------
-- Function 5: fn_can_enroll
-- Checks whether a student can enroll in a course.
-- Returns 'YES' or a reason why enrollment is not allowed.
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_seats_left     NUMBER;
    v_count          NUMBER;
    v_course_level   VARCHAR2(1);
BEGIN
    -- Check whether the student exists and is active.
    BEGIN
        SELECT status, gpa
        INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Student not found';
    END;

    IF UPPER(v_student_status) <> 'ACTIVE' THEN
        RETURN 'Student is not active';
    END IF;

    -- Check whether the course exists.
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Course not found';
    END;

    -- Check whether the student is already enrolled.
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'Already enrolled in this course';
    END IF;

    -- Check course capacity.
    v_seats_left := fn_seats_left(p_course_id);

    IF v_seats_left <= 0 THEN
        RETURN 'Course is full';
    END IF;

    -- Check GPA requirement for 500-level courses.
    v_course_level := SUBSTR(
        REGEXP_SUBSTR(v_course_code, '[0-9]+'),
        1,
        1
    );

    IF v_course_level = '5' THEN
        IF v_student_gpa IS NULL OR v_student_gpa < 3.0 THEN
            RETURN 'GPA requirement not met for 500-level course';
        END IF;
    END IF;

    RETURN 'YES';
END fn_can_enroll;
/
