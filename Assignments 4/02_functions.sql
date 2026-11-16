NAMES:MURISA FRANCINE
ID:20252SEN235
CREATE OR REPLACE FUNCTION fn_letter_grade (
  p_score IN enrollments.score%TYPE
) RETURN VARCHAR2
IS
  v_grade enrollments.grade%TYPE;
BEGIN
  IF p_score IS NULL THEN
    RETURN NULL;
  END IF;

  v_grade := CASE
               WHEN p_score >= 90 THEN 'A'
               WHEN p_score >= 80 THEN 'B'
               WHEN p_score >= 70 THEN 'C'
               WHEN p_score >= 60 THEN 'D'
               ELSE 'F'
             END;
  RETURN v_grade;
END fn_letter_grade;
/
SHOW ERRORS FUNCTION fn_letter_grade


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
SHOW ERRORS FUNCTION fn_student_name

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
    RETURN NULL;
END fn_seats_left;
/
SHOW ERRORS FUNCTION fn_seats_left

CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  v_avg NUMBER;
BEGIN
  SELECT ROUND(AVG(score), 2)
  INTO   v_avg
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    score IS NOT NULL;

  RETURN v_avg;   -- AVG over no rows gives NULL
END fn_student_average;
/
SHOW ERRORS FUNCTION fn_student_average


CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  v_status      students.status%TYPE;
  v_gpa         students.gpa%TYPE;
  v_course_code courses.course_code%TYPE;
  v_count       NUMBER;
BEGIN
 
  BEGIN
    SELECT status, gpa
    INTO   v_status, v_gpa
    FROM   students
    WHERE  student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'STUDENT NOT FOUND';
  END;

  -- R1
  IF v_status IS NULL OR v_status <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;


  BEGIN
    SELECT course_code
    INTO   v_course_code
    FROM   courses
    WHERE  course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'COURSE NOT FOUND';
  END;

  -- R2
  SELECT COUNT(*)
  INTO   v_count
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    course_id  = p_course_id;

  IF v_count > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- R3 
  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- R4: 
  IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
     AND NVL(v_gpa, 0) < 3.0 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/
SHOW ERRORS FUNCTION fn_can_enroll


SELECT e.enrollment_id,
       fn_student_name(e.student_id)               AS student_name,
       c.course_code,
       e.score,
       fn_letter_grade(e.score)                    AS letter,
       fn_seats_left(e.course_id)                  AS seats_left,
       fn_student_average(e.student_id)            AS student_avg,
       fn_can_enroll(e.student_id, 110)            AS can_enroll
FROM   enrollments e
       JOIN courses c ON c.course_id = e.course_id
WHERE  e.enrollment_id <= 10
ORDER  BY e.enrollment_id;


COLUMN unknown_student FORMAT A16
COLUMN grade_of_null   FORMAT A13
COLUMN chk1            FORMAT A18
COLUMN chk2            FORMAT A18
SELECT fn_student_name(9999)       AS unknown_student,
       fn_seats_left(999)          AS seats_unknown_course,
       fn_letter_grade(NULL)       AS grade_of_null,
       fn_student_average(9999)    AS avg_unknown,
       fn_can_enroll(9999, 101)    AS chk1,
       fn_can_enroll(1001, 999)    AS chk2
FROM   dual;
