-- ============================================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 1: HELPER FUNCTIONS
-- Schema: ALAA
-- Author: [Alaa Balhusn] | ID: [28530]
-- ============================================================

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Alaa Balhusn | ID: [28530]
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
-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns the first and last name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (student full name or 'Unknown student')
-- Rules   : None
-- Author  : Alaa Balhusn | ID: [28530]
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
-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates the remaining seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (remaining seats), or NULL if course doesn't exist
-- Rules   : R3
-- Author  : Alaa Balhusn | ID: [28530]
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_seats NUMBER;
BEGIN
    SELECT max_students -
           (SELECT COUNT(*)
            FROM enrollments
            WHERE course_id = p_course_id
            AND status = 'Active')
    INTO v_seats
    FROM courses
    WHERE course_id = p_course_id;

    RETURN v_seats;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/
-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates the average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (average rounded to 2 decimal places), or NULL
-- Rules   : R7
-- Author  : Alaa Balhusn | ID: [28530]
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
-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 (OK or the first rule that fails)
-- Rules   : R1, R2, R3, R4
-- Author  : Alaa Balhusn | ID: [28530]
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
BEGIN

    -- Check 1 and 2: Student existence and status
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;


    -- Check 3: Course existence
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;


    -- Check 4: Already enrolled
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
    AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;


    -- Check 5: Course capacity
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;


    -- Check 6: GPA requirement for 500-level courses
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;


    -- All conditions passed
    RETURN 'OK';

END;
/
-- ===========================================
-- CHECKING:
-- ===========================================
SELECT
    student_id,
    fn_student_name(student_id) AS student_name,
    fn_student_average(student_id) AS average_score
FROM students;

SELECT
    course_id,
    course_code,
    fn_seats_left(course_id) AS seats_left
FROM courses;

SELECT
    enrollment_id,
    score,
    fn_letter_grade(score) AS letter_grade
FROM enrollments

SELECT
    fn_can_enroll(1010, 103) AS enrollment_check
FROM dual;

-- ============================================================
-- END OF PHASE 1
-- ============================================================
