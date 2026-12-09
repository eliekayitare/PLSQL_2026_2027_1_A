-- ===========================================
-- script  : 02_functions
-- purpose : helper functions used by enrollment and scoring procedures
-- rules   : r3 (seats), r5 (rounding), r6 (letter grade), r7 (gpa)
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- ===========================================
-- function : fn_letter_grade
-- purpose  : converts a numeric score to a letter grade (A/B/C/D/F)
-- params   : p_score IN NUMBER
-- returns  : letter grade VARCHAR2, or NULL when score is NULL
-- rules    : r6
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL    THEN RETURN NULL;
    ELSIF p_score >= 90   THEN RETURN 'A';
    ELSIF p_score >= 80   THEN RETURN 'B';
    ELSIF p_score >= 70   THEN RETURN 'C';
    ELSIF p_score >= 60   THEN RETURN 'D';
    ELSE                       RETURN 'F';
    END IF;
END fn_letter_grade;
/

-- ===========================================
-- function : fn_student_name
-- purpose  : returns first_name || ' ' || last_name for a student
-- params   : p_student_id IN students.student_id%TYPE
-- returns  : full name VARCHAR2; 'Unknown Student' when not found
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
    v_name VARCHAR2(201);
BEGIN
    SELECT first_name || ' ' || last_name
      INTO v_name
      FROM students
     WHERE student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown Student';
END fn_student_name;
/

-- ===========================================
-- function : fn_seats_left
-- purpose  : returns max_students minus active enrollment count for a course
-- params   : p_course_id IN courses.course_id%TYPE
-- returns  : seats available NUMBER; NULL when course does not exist
-- rules    : r3
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students
      INTO v_max
      FROM courses
     WHERE course_id = p_course_id;

    SELECT COUNT(*)
      INTO v_active
      FROM enrollments
     WHERE course_id = p_course_id
       AND status = 'Active';

    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- function : fn_student_average
-- purpose  : averages all non-null graded scores for a student, rounded to 2dp
-- params   : p_student_id IN students.student_id%TYPE
-- returns  : average score NUMBER; NULL when no graded scores exist
-- rules    : r7
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
      INTO v_avg
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;
    RETURN v_avg;
END fn_student_average;
/

-- ===========================================
-- function : fn_can_enroll
-- purpose  : validates enrollment eligibility; returns 'ok' or the first failure reason
-- params   : p_student_id IN students.student_id%TYPE
--            p_course_id  IN courses.course_id%TYPE
-- returns  : 'ok' | 'student not found' | 'student not active' | 'course not found'
--            | 'already enrolled' | 'course full' | 'gpa too low'
-- rules    : r1 (active student), r2 (no duplicate), r3 (capacity), r4 (500-level gpa)
-- ===========================================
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
    -- r1: student must exist and be active
    BEGIN
        SELECT status, gpa
          INTO v_status, v_gpa
          FROM students
         WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'student not found';
    END;

    IF NVL(v_status, 'unknown') <> 'Active' THEN
        RETURN 'student not active';
    END IF;

    -- course must exist
    BEGIN
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'course not found';
    END;

    -- r2: no duplicate enrollment
    SELECT COUNT(*)
      INTO v_count
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id  = p_course_id;

    IF v_count > 0 THEN RETURN 'already enrolled'; END IF;

    -- r3: course must have seats available
    IF NVL(fn_seats_left(p_course_id), 0) <= 0 THEN
        RETURN 'course full';
    END IF;

    -- r4: 500-level courses require GPA >= 3.0
    IF SUBSTR(v_course_code, 3, 1) = '5' AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'gpa too low';
    END IF;

    RETURN 'ok';
END fn_can_enroll;
/

-- Quick smoke test
SELECT course_code,
       fn_letter_grade(87.3)      AS letter_grade,
       fn_seats_left(course_id)   AS seats_left
  FROM courses
 WHERE ROWNUM <= 5;

SELECT student_id,
       fn_student_name(student_id)    AS student_name,
       fn_student_average(student_id) AS average_score
  FROM students
 WHERE ROWNUM <= 5;

SELECT fn_can_enroll(1010, 103) AS enrollment_check FROM dual;
