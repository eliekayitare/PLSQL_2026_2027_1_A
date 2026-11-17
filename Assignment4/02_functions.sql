-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : Kelly TUYISENGE | ID: 28417
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER)
RETURN VARCHAR2 IS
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
END fn_letter_grade;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns the first and last name of a student
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (first and last name), or 'Unknown student'
--           when the ID does not exist
-- Rules : none
-- Author : Kelly TUYISENGE | ID: 28417
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
  p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
  v_name VARCHAR2(100);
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
-- Purpose : seats still free in a course
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students minus Active enrollments), or NULL
--           when the course does not exist
-- Rules : R3
-- Author : Kelly TUYISENGE | ID: 28417
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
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
  AND    status = 'Active';

  RETURN v_max - v_active;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;   -- the course does not exist
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (2 decimal places), or NULL when nothing is graded
-- Rules : R7 (the average part)
-- Author : Kelly TUYISENGE | ID: 28417
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
  v_avg NUMBER;
BEGIN
  -- AVG always returns one row, and it is NULL when no row is graded,
  -- so no exception handler is needed here.
  SELECT ROUND(AVG(score), 2)
  INTO   v_avg
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    score IS NOT NULL;

  RETURN v_avg;
END fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks whether a student may enroll in a course
-- Params : p_student_id IN students.student_id%TYPE
--          p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK', or the first rule that fails, checked in
--           this order: 'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE',
--           'COURSE NOT FOUND', 'ALREADY ENROLLED', 'COURSE FULL',
--           'GPA TOO LOW'
-- Rules : R1, R2, R3, R4
-- Author : Kelly TUYISENGE | ID: 28417
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
  v_count  NUMBER;
BEGIN
  -- Check 1: does the student exist?
  BEGIN
    SELECT status, gpa
    INTO   v_status, v_gpa
    FROM   students
    WHERE  student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'STUDENT NOT FOUND';
  END;

  -- Check 2 (R1): only Active students may enroll
  IF NVL(v_status, '?') <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  -- Check 3: does the course exist?
  BEGIN
    SELECT course_code
    INTO   v_code
    FROM   courses
    WHERE  course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'COURSE NOT FOUND';
  END;

  -- Check 4 (R2): no second enrollment in the same course
  SELECT COUNT(*)
  INTO   v_count
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    course_id  = p_course_id;

  IF v_count > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- Check 5 (R3): reuse fn_seats_left instead of repeating its logic
  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- Check 6 (R4): a 500-level course has 5 as the first digit of the
  -- number in its code (CS501), and needs a GPA of at least 3.0
  IF SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1) = '5'
     AND NVL(v_gpa, 0) < 3.0 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

-- ===========================================
-- Proof that the functions work inside SQL (one SELECT per function,
-- on real rows)
-- ===========================================
SELECT enrollment_id, score, fn_letter_grade(score) AS letter_grade
FROM enrollments
WHERE enrollment_id IN (1, 3, 4, 5)
ORDER BY enrollment_id;

SELECT student_id, fn_student_name(student_id) AS student_name
FROM students
WHERE student_id IN (1001, 1002, 1003);

SELECT course_code, max_students, fn_seats_left(course_id) AS seats_left
FROM courses
ORDER BY course_code;

SELECT student_id, fn_student_average(student_id) AS average_score
FROM students
WHERE student_id IN (1001, 1002, 1003);

SELECT 1010 AS student_id, 103 AS course_id, fn_can_enroll(1010, 103) AS result FROM dual
UNION ALL
SELECT 1001, 101, fn_can_enroll(1001, 101) FROM dual
UNION ALL
SELECT 1016, 110, fn_can_enroll(1016, 110) FROM dual
UNION ALL
SELECT 9999, 101, fn_can_enroll(9999, 101) FROM dual
UNION ALL
SELECT 1030, 999, fn_can_enroll(1030, 999) FROM dual;