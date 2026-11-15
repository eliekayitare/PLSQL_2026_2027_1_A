-- ===========================================
-- PHASE 1: Helper functions
-- Functions never change data and never COMMIT or ROLLBACK (R9).
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER)
RETURN VARCHAR2 IS
BEGIN
  RETURN CASE
           WHEN p_score IS NULL THEN NULL
           WHEN p_score >= 90   THEN 'A'
           WHEN p_score >= 80   THEN 'B'
           WHEN p_score >= 70   THEN 'C'
           WHEN p_score >= 60   THEN 'D'
           ELSE 'F'
         END;
END fn_letter_grade;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns first + last name of a student
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2, or 'Unknown student' if the ID does not exist
-- Rules : (none)
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
  p_student_id IN students.student_id%TYPE)
RETURN VARCHAR2 IS
  v_name VARCHAR2(101);
BEGIN
  SELECT first_name || ' ' || last_name
  INTO   v_name
  FROM   students
  WHERE  student_id = p_student_id;
  RETURN v_name;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN 'Unknown student';
END fn_student_name;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : max_students minus the number of Active enrollments
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER, or NULL if the course does not exist
-- Rules : R3
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE)
RETURN NUMBER IS
  v_max    courses.max_students%TYPE;
  v_active NUMBER;
BEGIN
  SELECT max_students INTO v_max
  FROM   courses
  WHERE  course_id = p_course_id;

  SELECT COUNT(*) INTO v_active
  FROM   enrollments
  WHERE  course_id = p_course_id
  AND    status = 'Active';

  RETURN v_max - v_active;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores (2 decimals)
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER, or NULL if nothing is graded
-- Rules : R7 (input to the GPA formula)
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE)
RETURN NUMBER IS
  v_avg NUMBER;
BEGIN
  -- AVG ignores NULL scores and returns NULL (no exception) when nothing is graded
  SELECT ROUND(AVG(score), 2) INTO v_avg
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    score IS NOT NULL;
  RETURN v_avg;
END fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks the enrollment rules in order, returns 'OK' or the first failure
-- Params : p_student_id IN students.student_id%TYPE,
--          p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK' or the reason text)
-- Rules : R1, R2, R3, R4
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE)
RETURN VARCHAR2 IS
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
  v_count  NUMBER;
BEGIN
  -- 1. the student must exist
  BEGIN
    SELECT status, gpa INTO v_status, v_gpa
    FROM   students WHERE student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
  END;

  -- 2. R1: the student must be Active
  IF NVL(v_status, 'x') <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  -- 3. the course must exist
  BEGIN
    SELECT course_code INTO v_code
    FROM   courses WHERE course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
  END;

  -- 4. R2: no double enrollment
  SELECT COUNT(*) INTO v_count
  FROM   enrollments
  WHERE  student_id = p_student_id AND course_id = p_course_id;
  IF v_count > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- 5. R3: seats left (reuse fn_seats_left)
  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- 6. R4: a 500-level course (first digit of the number in the code) needs GPA >= 3.0
  IF SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1) = '5'
     AND NVL(v_gpa, 0) < 3.0 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

SHOW ERRORS

-- ===== Proof that every function works inside SQL statements =====
SELECT course_code, fn_seats_left(course_id) AS seats_left
FROM   courses
ORDER BY course_code;

SELECT enrollment_id, score, fn_letter_grade(score) AS letter
FROM   enrollments
WHERE  enrollment_id <= 10
ORDER BY enrollment_id;

SELECT student_id, fn_student_name(student_id) AS name,
       fn_student_average(student_id) AS avg_score
FROM   students
WHERE  student_id BETWEEN 1001 AND 1010
ORDER BY student_id;

SELECT fn_student_name(9999) AS unknown_student,
       fn_seats_left(999)    AS missing_course
FROM   dual;

SELECT student_id, fn_can_enroll(student_id, 110) AS can_enroll
FROM   students
WHERE  student_id IN (1016, 1001, 9999)
ORDER BY student_id;
