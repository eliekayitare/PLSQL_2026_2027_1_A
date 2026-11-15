-- ============================================================
-- File    : 02_functions.sql
-- Phase 1 : Helper Functions
-- Student : Melissa | ID: 28478
-- ============================================================
-- Five read-only functions that can be called from SQL.
-- None of them modify data (required so they work in SELECT).


-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Melissa | ID: 28478
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade(
    p_score IN NUMBER
) RETURN VARCHAR2 IS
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


-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns the full name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 - 'First Last', or 'Unknown student' if ID not found
-- Rules   : none
-- Author  : Melissa | ID: 28478
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name(
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name
      INTO v_name
      FROM students
     WHERE student_id = p_student_id;

    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/


-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : returns the number of seats still available in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER - max_students minus active enrollments,
--           or NULL if the course does not exist
-- Rules   : R3
-- Author  : Melissa | ID: 28478
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left(
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
    v_max      courses.max_students%TYPE;
    v_active   NUMBER;
BEGIN
    SELECT max_students INTO v_max
      FROM courses
     WHERE course_id = p_course_id;

    SELECT COUNT(*) INTO v_active
      FROM enrollments
     WHERE course_id = p_course_id
       AND status = 'Active';

    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/


-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : returns the average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER - average rounded to 2 decimals,
--           or NULL if nothing is graded
-- Rules   : R7 (partial)
-- Author  : Melissa | ID: 28478
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average(
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
      INTO v_avg
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;

    -- AVG returns NULL when no rows match, so v_avg is NULL
    -- for students with no graded courses
    RETURN v_avg;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/


-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 - 'OK' or the first rule that fails:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE' (R1),
--           'COURSE NOT FOUND', 'ALREADY ENROLLED' (R2),
--           'COURSE FULL' (R3, uses fn_seats_left),
--           'GPA TOO LOW' (R4)
-- Rules   : R1, R2, R3, R4
-- Author  : Melissa | ID: 28478
-- ===========================================
-- Note: Returns VARCHAR2 instead of BOOLEAN because Oracle SQL
-- does not support BOOLEAN in SELECT statements.  A BOOLEAN
-- function could not be called from a query, which is required
-- in Phase 1 (the SELECT test) and in Phase 4.  Returning the
-- reason as text also tells the caller exactly which rule failed.
CREATE OR REPLACE FUNCTION fn_can_enroll(
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_exists      NUMBER;
    v_status      students.status%TYPE;
    v_course_code courses.course_code%TYPE;
    v_gpa         students.gpa%TYPE;
    v_num_part    VARCHAR2(10);
BEGIN
    -- 1. Student must exist
    SELECT COUNT(*) INTO v_exists
      FROM students
     WHERE student_id = p_student_id;
    IF v_exists = 0 THEN
        RETURN 'STUDENT NOT FOUND';
    END IF;

    -- 2. Student must be Active (R1)
    SELECT status INTO v_status
      FROM students
     WHERE student_id = p_student_id;
    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3. Course must exist
    SELECT COUNT(*) INTO v_exists
      FROM courses
     WHERE course_id = p_course_id;
    IF v_exists = 0 THEN
        RETURN 'COURSE NOT FOUND';
    END IF;

    -- 4. Must not already be enrolled (R2)
    SELECT COUNT(*) INTO v_exists
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id  = p_course_id
       AND status     = 'Active';
    IF v_exists > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5. Course must not be full (R3 - use fn_seats_left)
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6. 500-level courses require GPA >= 3.0 (R4)
    SELECT course_code INTO v_course_code
      FROM courses
     WHERE course_id = p_course_id;

    -- Extract the numeric portion of the course code
    v_num_part := REGEXP_REPLACE(v_course_code, '[^0-9]', '');

    -- If the first digit is 5, it is a 500-level course
    IF SUBSTR(v_num_part, 1, 1) = '5' THEN
        SELECT gpa INTO v_gpa
          FROM students
         WHERE student_id = p_student_id;
        IF NVL(v_gpa, 0) < 3.0 THEN
            RETURN 'GPA TOO LOW';
        END IF;
    END IF;

    RETURN 'OK';
END;
/


-- ===========================================
-- Phase 1 test: call each function from SQL
-- Student: Melissa | ID: 28478
-- ===========================================

PROMPT === fn_letter_grade test ===
SELECT fn_letter_grade(92.5) AS grade_92,
       fn_letter_grade(78.3) AS grade_78,
       fn_letter_grade(NULL) AS grade_null
FROM dual;

PROMPT === fn_student_name test ===
SELECT student_id, fn_student_name(student_id) AS full_name
FROM students
WHERE student_id IN (1001, 1010, 9999);

PROMPT === fn_seats_left test ===
SELECT course_id, course_code, course_name,
       fn_seats_left(course_id) AS seats_left
FROM courses
WHERE course_id IN (101, 103, 115);

PROMPT === fn_student_average test ===
SELECT student_id, fn_student_name(student_id) AS name,
       fn_student_average(student_id) AS avg_score
FROM students
WHERE student_id IN (1001, 1002, 1003);

PROMPT === fn_can_enroll test ===
SELECT 1010 AS student_id, 103 AS course_id,
       fn_can_enroll(1010, 103) AS result FROM dual
UNION ALL
SELECT 1001, 101, fn_can_enroll(1001, 101) FROM dual
UNION ALL
SELECT 9999, 101, fn_can_enroll(9999, 101) FROM dual;
