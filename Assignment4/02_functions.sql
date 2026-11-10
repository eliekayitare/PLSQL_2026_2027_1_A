-- SCRIPT  : 02_functions.sql   (Phase 1 - Helper functions)
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Project : Assignment 4 - The AUCA Registrar Module
-- Run as  : LECTURER on XEPDB1 (after 01_setup_and_baseline.sql)
-- Note    : None of these functions changes data (R9), so all of
--           them can be called from SQL statements.

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- FUNCTION: fn_letter_grade
-- Purpose : converts a numeric score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : MUTAMU KEZA Belinda | ID: 28774

CREATE OR REPLACE FUNCTION fn_letter_grade (
  p_score IN NUMBER
) RETURN VARCHAR2
DETERMINISTIC
IS
BEGIN
  RETURN CASE
           WHEN p_score IS NULL THEN NULL      -- NULL must be tested first,
           WHEN p_score >= 90   THEN 'A'       -- otherwise it would fall into ELSE
           WHEN p_score >= 80   THEN 'B'
           WHEN p_score >= 70   THEN 'C'
           WHEN p_score >= 60   THEN 'D'
           ELSE 'F'
         END;
END fn_letter_grade;
/

-- FUNCTION: fn_student_name
-- Purpose : returns the full name (first and last) of a student

CREATE OR REPLACE FUNCTION fn_student_name (
  p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
  v_first students.first_name%TYPE;
  v_last  students.last_name%TYPE;
BEGIN
  SELECT first_name, last_name
  INTO   v_first, v_last
  FROM   students
  WHERE  student_id = p_student_id;

  RETURN v_first || ' ' || v_last;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN 'Unknown student';
END fn_student_name;
/

-- FUNCTION: fn_seats_left
-- Purpose : seats still available in a course

CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
  v_max    courses.max_students%TYPE;
  v_active NUMBER;
BEGIN
  SELECT max_students
  INTO   v_max
  FROM   courses
  WHERE  course_id = p_course_id;

  SELECT COUNT(*)
  INTO   v_active
  FROM   enrollments
  WHERE  course_id = p_course_id
  AND    status    = 'Active';

  RETURN v_max - v_active;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;                               -- course does not exist
END fn_seats_left;
/

-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores

CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  v_avg NUMBER;
BEGIN
  -- AVG ignores NULL scores and returns NULL (not an error) when no row has a score
  SELECT ROUND(AVG(score), 2)
  INTO   v_avg
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    score IS NOT NULL;

  RETURN v_avg;
END fn_student_average;
/

-- FUNCTION: fn_can_enroll
-- Purpose : tells whether a student may enroll in a course; returns the
--           first rule that fails, checked in a fixed order

CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  c_active_status CONSTANT students.status%TYPE := 'Active';
  c_senior_level  CONSTANT VARCHAR2(1)          := '5';    -- 500-level courses (R4)
  c_min_gpa       CONSTANT students.gpa%TYPE    := 3.0;    -- minimum GPA for them (R4)

  v_status  students.status%TYPE;
  v_gpa     students.gpa%TYPE;
  v_code    courses.course_code%TYPE;
  v_already NUMBER;
BEGIN
  -- 1. student exists?
  BEGIN
    SELECT status, gpa
    INTO   v_status, v_gpa
    FROM   students
    WHERE  student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'STUDENT NOT FOUND';
  END;

  -- 2. R1: only Active students
  IF NVL(v_status, 'x') <> c_active_status THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  -- 3. course exists?
  BEGIN
    SELECT course_code
    INTO   v_code
    FROM   courses
    WHERE  course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'COURSE NOT FOUND';
  END;

  -- 4. R2: not enrolled twice in the same course
  SELECT COUNT(*)
  INTO   v_already
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    course_id  = p_course_id;

  IF v_already > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- 5. R3: seats left (reuses fn_seats_left)
  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- 6. R4: first digit of the course number is 5 -> GPA of at least 3.0
  IF REGEXP_SUBSTR(v_code, '[0-9]') = c_senior_level
     AND NVL(v_gpa, 0) < c_min_gpa THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

-- Compilation check: both queries must return NO rows / all VALID

SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;

SELECT object_name, status
FROM   user_objects
WHERE  object_type = 'FUNCTION'
ORDER  BY object_name;

-- Proof that every function works inside SQL (real rows)

-- fn_seats_left: expected CS202 = 15 left, ENG101 = 32 left
SELECT course_code, course_name, max_students,
       fn_seats_left(course_id) AS seats_left
FROM   courses
ORDER  BY course_code;

-- fn_student_name + fn_student_average: expected 1001 -> Alice Johnson, 88.5
SELECT student_id,
       fn_student_name(student_id)    AS full_name,
       fn_student_average(student_id) AS average_score
FROM   students
WHERE  student_id <= 1010
ORDER  BY student_id;

-- fn_letter_grade: expected A, A, B, ... (enrollment 3 has no score -> NULL)
SELECT enrollment_id, student_id, course_id, score,
       fn_letter_grade(score) AS computed_grade,
       grade                  AS stored_grade
FROM   enrollments
WHERE  enrollment_id <= 12
ORDER  BY enrollment_id;

-- fn_can_enroll: expected OK / ALREADY ENROLLED / GPA TOO LOW /
--                STUDENT NOT FOUND / COURSE NOT FOUND
SELECT p.student_id, p.course_id,
       fn_can_enroll(p.student_id, p.course_id) AS verdict
FROM  (SELECT 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
       SELECT 1001, 101 FROM dual UNION ALL
       SELECT 1016, 110 FROM dual UNION ALL
       SELECT 9999, 101 FROM dual UNION ALL
       SELECT 1030, 999 FROM dual) p;

-- All five functions in ONE statement, on real enrollment rows
SELECT e.enrollment_id,
       fn_student_name(e.student_id)              AS student,
       e.score,
       fn_letter_grade(e.score)                   AS letter,
       fn_student_average(e.student_id)           AS student_avg,
       fn_seats_left(e.course_id)                 AS seats_left,
       fn_can_enroll(e.student_id, e.course_id)   AS can_enroll_again
FROM   enrollments e
WHERE  e.enrollment_id <= 8
ORDER  BY e.enrollment_id;

-- Boundary values of the grade scale (R6)
SELECT fn_letter_grade(90)   AS g90,   fn_letter_grade(89.5) AS g89_5,
       fn_letter_grade(80)   AS g80,   fn_letter_grade(70)   AS g70,
       fn_letter_grade(60)   AS g60,   fn_letter_grade(59.5) AS g59_5,
       fn_letter_grade(NULL) AS g_null
FROM   dual;
