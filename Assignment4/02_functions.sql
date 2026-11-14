-- ============================================================
-- AUCA Registrar Module - Assignment 4
-- File: 02_functions.sql
-- Phase 1: Required standalone functions


-- ============================================================

SET SERVEROUTPUT ON;

-- 1. Return the letter grade for a score.
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2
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

-- 2. Return a student's full name, or 'Unknown student'.
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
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

-- 3. Return the number of available seats in a course.
-- Only Active enrollments count toward course capacity.
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
    v_max_students courses.max_students%TYPE;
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

-- 4. Return the average of a student's graded scores.
-- Rows without a score are ignored. Return NULL if no score exists.
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER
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

-- 5. Check whether a student can enroll in a course.
-- The first failure in the required order is returned.
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_id      courses.course_id%TYPE;
    v_duplicate_count NUMBER;
BEGIN
    -- Check 1: Student exists.
    BEGIN
        SELECT status, gpa
          INTO v_student_status, v_student_gpa
          FROM students
         WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Check 2: Student is Active.
    IF v_student_status <> 'Active' OR v_student_status IS NULL THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check 3: Course exists.
    BEGIN
        SELECT course_id
          INTO v_course_id
          FROM courses
         WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Check 4: Student is not already enrolled in this course.
    SELECT COUNT(*)
      INTO v_duplicate_count
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id = p_course_id;

    IF v_duplicate_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check 5: Course has an available seat.
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check 6: 500-level courses require GPA of at least 3.0.
    -- Assumption: a numeric COURSE_ID of 500 or more represents
    -- a 500-level course because COURSE_CODE was not in the
    -- previous assignment schema supplied for this work.
    IF p_course_id >= 500 AND NVL(v_student_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/

-- ============================================================

-- Test fn_letter_grade.
SELECT fn_letter_grade(91) AS test_letter_grade
FROM dual;

-- Test fn_student_name using a real student.
SELECT student_id,
       fn_student_name(student_id) AS student_name
FROM students
WHERE ROWNUM = 1;

-- Test fn_seats_left using a real course.
SELECT course_id,
       fn_seats_left(course_id) AS seats_left
FROM courses
WHERE ROWNUM = 1;

-- Test fn_student_average using a real student.
SELECT student_id,
       fn_student_average(student_id) AS average_score
FROM students
WHERE ROWNUM = 1;

-- Test fn_can_enroll using a real student and a real course.
SELECT s.student_id,
       c.course_id,
       fn_can_enroll(s.student_id, c.course_id) AS enrollment_check
FROM students s
CROSS JOIN courses c
WHERE ROWNUM = 1;

