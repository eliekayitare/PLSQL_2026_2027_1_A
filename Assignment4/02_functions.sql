/* ============================================================================
   ASSIGNMENT 4 - THE AUCA REGISTRAR MODULE
   Script  : 02_functions.sql   (Phase 1 - Helper functions)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   Note    : none of these functions changes data (no DML, no COMMIT), so
             all of them can be called from a SELECT statement.
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
  p_score IN NUMBER
) RETURN VARCHAR2
IS
BEGIN
  -- Searched CASE: the first true branch wins, so each branch only needs
  -- the lower bound ("80 to below 90" is reached only when score < 90).
  RETURN CASE
           WHEN p_score IS NULL THEN NULL
           WHEN p_score >= 90   THEN 'A'
           WHEN p_score >= 80   THEN 'B'
           WHEN p_score >= 70   THEN 'C'
           WHEN p_score >= 60   THEN 'D'
           ELSE                      'F'
         END;
END fn_letter_grade;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns the full name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 'First Last', or 'Unknown student' if the ID does not exist
-- Rules   : none (helper used in messages for R8)
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
  p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
  v_first students.first_name%TYPE;
  v_last  students.last_name%TYPE;
BEGIN
  SELECT first_name, last_name
    INTO v_first, v_last
    FROM students
   WHERE student_id = p_student_id;

  RETURN v_first || ' ' || v_last;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN 'Unknown student';
END fn_student_name;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : number of free seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER = max_students - number of Active enrollments,
--           or NULL if the course does not exist
-- Rules   : R3
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
  v_max    courses.max_students%TYPE;
  v_active NUMBER;
BEGIN
  -- First make sure the course exists (NO_DATA_FOUND -> NULL).
  SELECT max_students
    INTO v_max
    FROM courses
   WHERE course_id = p_course_id;

  -- COUNT(*) always returns one row, so this SELECT INTO never fails.
  SELECT COUNT(*)
    INTO v_active
    FROM enrollments
   WHERE course_id = p_course_id
     AND status    = 'Active';

  RETURN v_max - v_active;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimal places, NULL if nothing is graded
-- Rules   : R7 (input for the GPA calculation)
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  v_avg NUMBER;
BEGIN
  -- AVG ignores NULL scores, and returns NULL when no score exists at all,
  -- which is exactly the "nothing graded" result we need.
  SELECT ROUND(AVG(score), 2)
    INTO v_avg
    FROM enrollments
   WHERE student_id = p_student_id
     AND score IS NOT NULL;

  RETURN v_avg;
END fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks every enrollment rule for one student / course pair
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 'OK', or the first failing rule in this order:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3 (through fn_seats_left), R4
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  c_min_gpa_500  CONSTANT students.gpa%TYPE := 3.0;   -- R4 threshold
  c_level_500    CONSTANT VARCHAR2(1)       := '5';   -- R4 course level digit

  v_status       students.status%TYPE;
  v_gpa          students.gpa%TYPE;
  v_course_code  courses.course_code%TYPE;
  v_existing     NUMBER;
BEGIN
  -- 1. Student exists?  2. Student Active? (R1)
  BEGIN
    SELECT status, gpa
      INTO v_status, v_gpa
      FROM students
     WHERE student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'STUDENT NOT FOUND';
  END;

  IF NVL(v_status, 'x') != 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  -- 3. Course exists?
  BEGIN
    SELECT course_code
      INTO v_course_code
      FROM courses
     WHERE course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'COURSE NOT FOUND';
  END;

  -- 4. Already enrolled? (R2) - any existing row for the pair counts.
  SELECT COUNT(*)
    INTO v_existing
    FROM enrollments
   WHERE student_id = p_student_id
     AND course_id  = p_course_id;

  IF v_existing > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- 5. Course full? (R3) - reuse fn_seats_left instead of recounting.
  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- 6. 500-level course needs GPA >= 3.0 (R4).
  --    The level is derived from the first digit of the course code
  --    (CS501 -> '5'), not from a hard-coded list of course IDs.
  IF REGEXP_SUBSTR(v_course_code, '[0-9]') = c_level_500
     AND NVL(v_gpa, 0) < c_min_gpa_500 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

SHOW ERRORS

-- ============================================================================
-- Proof that the functions work inside SQL (one SELECT, real rows)
-- ============================================================================
SELECT e.enrollment_id,
       e.student_id,
       fn_student_name(e.student_id)          AS student_name,
       c.course_code,
       fn_seats_left(e.course_id)             AS seats_left,
       e.score,
       fn_letter_grade(e.score)               AS letter_grade,
       fn_student_average(e.student_id)       AS student_avg,
       fn_can_enroll(e.student_id, 101)       AS can_enroll_in_101
  FROM enrollments e
  JOIN courses c ON c.course_id = e.course_id
 WHERE e.enrollment_id <= 10
 ORDER BY e.enrollment_id;

-- Edge cases for the "not found" / NULL branches
SELECT fn_letter_grade(NULL)      AS grade_of_null,
       fn_letter_grade(59.5)      AS grade_59_5,
       fn_student_name(9999)      AS name_9999,
       fn_seats_left(999)         AS seats_999,
       fn_can_enroll(9999, 101)   AS t6,
       fn_can_enroll(1030, 999)   AS t7
  FROM dual;
