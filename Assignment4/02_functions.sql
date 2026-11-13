-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Mugisha David ID: 28351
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
-- Purpose : returns first and last name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2; 'Unknown student' if the ID does not exist
-- Rules   : none
-- Author  : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN students.student_id%TYPE)
RETURN VARCHAR2 IS
  v_name VARCHAR2(200);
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
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students - Active enrollments); NULL if course missing
-- Rules   : R3
-- Author  : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN courses.course_id%TYPE)
RETURN NUMBER IS
  v_max    courses.max_students%TYPE;
  v_active NUMBER;
BEGIN
  SELECT max_students INTO v_max
  FROM   courses
  WHERE  course_id = p_course_id;

  SELECT COUNT(*) INTO v_active
  FROM   enrollments
  WHERE  course_id = p_course_id AND status = 'Active';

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
-- Returns : NUMBER (2 decimals); NULL if nothing is graded
-- Rules   : R7 (input to the GPA)
-- Author  : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (p_student_id IN students.student_id%TYPE)
RETURN NUMBER IS
  v_avg NUMBER;
BEGIN
  SELECT ROUND(AVG(score), 2)
  INTO   v_avg
  FROM   enrollments
  WHERE  student_id = p_student_id AND score IS NOT NULL;
  RETURN v_avg;            -- AVG over zero rows is NULL, no exception
END fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks R1-R4 and returns 'OK' or the first failing rule
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK', 'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE',
--           'COURSE NOT FOUND', 'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3, R4
-- Author  : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
  v_status  students.status%TYPE;
  v_gpa     students.gpa%TYPE;
  v_code    courses.course_code%TYPE;
  v_count   NUMBER;
BEGIN
  -- 1. student exists / R1 active
  BEGIN
    SELECT status, gpa INTO v_status, v_gpa
    FROM   students WHERE student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
  END;
  IF v_status <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  -- 2. course exists
  BEGIN
    SELECT course_code INTO v_code
    FROM   courses WHERE course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
  END;

  -- 3. R2 not already enrolled (Active)
  SELECT COUNT(*) INTO v_count
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    course_id  = p_course_id
  AND    status     = 'Active';
  IF v_count > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- 4. R3 capacity (reuse fn_seats_left)
  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- 5. R4: 500-level needs GPA >= 3.0
  IF TO_NUMBER(SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1)) = 5
     AND NVL(v_gpa, 0) < 3.0 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

--======================================================================

SELECT c.course_code,
       fn_seats_left(c.course_id)          AS seats_left,
       fn_can_enroll(1010, c.course_id)    AS can_1010_enroll
FROM   courses c;

SELECT student_id, fn_student_name(student_id) AS name,
       fn_student_average(student_id)          AS avg_score,
       fn_letter_grade(fn_student_average(student_id)) AS letter
FROM   students;

SELECT fn_student_name(9999) FROM dual;   -- 'Unknown student'