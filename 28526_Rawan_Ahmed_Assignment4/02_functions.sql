
-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL
-- Rules   : R6
-- Author : Rawan Omer | ID: 28526
-- ===========================================

CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
)
RETURN VARCHAR2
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

SELECT
    fn_letter_grade(95) AS test_A,
    fn_letter_grade(85) AS test_B,
    fn_letter_grade(75) AS test_C,
    fn_letter_grade(65) AS test_D,
    fn_letter_grade(45) AS test_F,
    fn_letter_grade(NULL) AS test_NULL
FROM DUAL;



-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns a student's full name
-- Params  : p_student_id IN
-- Returns : VARCHAR2
-- Rules   : Supports enrollment validation
-- Author : Rawan Omer | ID: 28526
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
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


SELECT
    fn_student_name(1001) AS existing_student,
    fn_student_name(9999) AS missing_student
FROM DUAL;


-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates remaining course seats
-- Params  : p_course_id IN
-- Returns : NUMBER, or NULL if course not found
-- Rules   : R3
-- Author : Rawan Omer | ID: 28526
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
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

SELECT
    course_code,
    course_name,
    max_students,
    fn_seats_left(course_id) AS seats_left
FROM courses
ORDER BY course_code;

SELECT fn_seats_left(999) AS seats_left
FROM DUAL;

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates average graded scores
-- Params  : p_student_id IN
-- Returns : NUMBER, NULL if no graded courses
-- Rules   : R7
-- Author : Rawan Omer | ID: 28526
-- ===========================================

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
END;
/

SELECT
    student_id,
    first_name,
    last_name,
    fn_student_average(student_id) AS average_score
FROM students
ORDER BY student_id;

SELECT fn_student_average(9999) AS average_score
FROM DUAL;

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : returns 'OK' or the first enrollment rule that fails
-- Params : p_student_id IN students.student_id%TYPE,
--          p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK' or the failure reason)
-- Rules : R1, R2, R3, R4
-- Author : Rawan Omer | ID: 28526
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_count  NUMBER;
BEGIN
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa
          FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RETURN 'STUDENT NOT FOUND';
    END;
 
    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;
 
    BEGIN
        SELECT course_code INTO v_code
          FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RETURN 'COURSE NOT FOUND';
    END;
 
    SELECT COUNT(*) INTO v_count
      FROM enrollments
     WHERE student_id = p_student_id AND course_id = p_course_id;
    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;
 
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;
 
    IF SUBSTR(REGEXP_SUBSTR(v_code, '\d+'), 1, 1) = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;
 
    RETURN 'OK';
END fn_can_enroll;
/
 
SELECT student_id, fn_student_average(student_id) AS avg_score FROM students;
 
SELECT s.student_id, c.course_id, fn_can_enroll(s.student_id, c.course_id) AS result
  FROM students s CROSS JOIN courses c
 WHERE s.student_id IN (1010, 1001, 1016, 1020)
   AND c.course_id IN (101, 103, 110, 115)
 ORDER BY 1, 2;
 
SELECT object_name, status FROM user_objects WHERE object_type = 'FUNCTION' ORDER BY 1;
