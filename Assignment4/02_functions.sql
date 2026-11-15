
-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Elaf Omer | ID: 20251SEN471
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
SELECT fn_letter_grade(95) AS grade FROM dual;
SELECT fn_letter_grade(85) AS grade FROM dual;
SELECT fn_letter_grade(75) AS grade FROM dual;
SELECT fn_letter_grade(65) AS grade FROM dual;
SELECT fn_letter_grade(45) AS grade FROM dual;
SELECT fn_letter_grade(NULL) AS grade FROM dual;


-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns the full name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (full name or Unknown student)
-- Rules   : None directly
-- Author  : Elaf Omer | ID: 20251SEN471
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_name VARCHAR2(110);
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
    student_id,
    fn_student_name(student_id) AS student_name
FROM students
WHERE ROWNUM <= 5;

SELECT fn_student_name(9999) AS student_name
FROM dual;


-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates the remaining seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (remaining seats), NULL if course does not exist
-- Rules   : R3
-- Author  : Elaf Omer | ID: 20251SEN471
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_seats NUMBER;
BEGIN
    SELECT c.max_students - COUNT(e.enrollment_id)
    INTO v_seats
    FROM courses c
    LEFT JOIN enrollments e
        ON c.course_id = e.course_id
        AND e.status = 'Active'
    WHERE c.course_id = p_course_id
    GROUP BY c.max_students;

    RETURN v_seats;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;

END;
/

SELECT
    course_id,
    course_code,
    course_name,
    max_students,
    fn_seats_left(course_id) AS seats_left
FROM courses;


-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates the average of graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (average rounded to 2 decimals), NULL if no grades
-- Rules   : R7
-- Author  : Elaf Omer | ID: 20251SEN471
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
    fn_student_average(student_id) AS average_score
FROM students;



-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 (OK or first failed rule)
-- Rules   : R1, R2, R3, R4
-- Author  : Elaf Omer | ID: 20251SEN471
-- ===========================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count NUMBER;
    v_seats NUMBER;
BEGIN
    -- 1. Check whether student exists
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- 2. Check whether student is Active
    IF v_status <> 'Active' OR v_status IS NULL THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3. Check whether course exists
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4. Check whether student is already enrolled
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
    AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5. Check course capacity using fn_seats_left
    v_seats := fn_seats_left(p_course_id);

    IF v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6. Check GPA requirement for 500-level courses
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    -- All conditions passed
    RETURN 'OK';

END;
/
SELECT fn_can_enroll(1010, 103) AS result
FROM dual;
