-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER)
RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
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
-- Purpose : returns the names of students from the student_id
-- Params : p_student_id IN NUMBER
-- Returns : First and last name; 'Unknown student' if the ID does not exist.
-- Rules : _
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name ( p_student_id     IN NUMBER)
RETURN VARCHAR2 IS

V_NAME VARCHAR2(100);

BEGIN
    SELECT FIRST_NAME || ' ' || LAST_NAME AS STUDENT_NAME INTO V_NAME 
    FROM STUDENTS
    WHERE STUDENT_ID = p_student_id;
    RETURN V_NAME;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown Students!';

END;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : counts left seats in a course
-- Params : p_course_id IN NUMBER
-- Returns : Number of seats avaiable, NULL if the course does not exist.
-- Rules : _
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN NUMBER
)
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_active_students NUMBER;
    v_seats_left NUMBER;
BEGIN
    -- Get the maximum capacity of the course
    SELECT MAX_STUDENTS
    INTO v_max_students
    FROM COURSES
    WHERE COURSE_ID = p_course_id;

    -- Count students with active enrollments
    SELECT COUNT(*)
    INTO v_active_students
    FROM ENROLLMENTS
    WHERE COURSE_ID = p_course_id
      AND STATUS = 'Active';

    -- Calculate available seats
    v_seats_left := v_max_students - v_active_students;

    RETURN v_seats_left;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculating the average score of a student
-- Params : p_student_id IN NUMBER
-- Returns : Average of the student's graded scores; NULL if nothing is graded.
-- Rules : R5
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN NUMBER
)
RETURN NUMBER
IS
    v_average NUMBER;
BEGIN
    SELECT ROUND(AVG(SCORE)*2)/ 2
    INTO v_average
    FROM ENROLLMENTS
    WHERE STUDENT_ID = p_student_id
      AND SCORE IS NOT NULL;

    RETURN v_average;
END;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks all business rules to determine if a student can enroll in a course
-- Params  : p_student_id IN NUMBER
--           p_course_id  IN NUMBER
-- Returns : VARCHAR2 ('OK' or specific error message)
-- Rules   : R1, R2, R3, R4
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER
)
RETURN VARCHAR2
IS
    v_student_status STUDENTS.STATUS%TYPE;
    v_student_gpa    STUDENTS.GPA%TYPE;
    v_course_code    COURSES.COURSE_CODE%TYPE;
    v_duplicate      NUMBER;
    v_seats_left     NUMBER;

BEGIN
    -- Check whether the student exists
    BEGIN
        SELECT STATUS, GPA
        INTO v_student_status, v_student_gpa
        FROM STUDENTS
        WHERE STUDENT_ID = p_student_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- R1: Student must be active
    IF v_student_status IS NULL
       OR UPPER(v_student_status) <> 'ACTIVE' THEN

        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check whether the course exists
    BEGIN
        SELECT COURSE_CODE
        INTO v_course_code
        FROM COURSES
        WHERE COURSE_ID = p_course_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- R2: Check for duplicate enrollment
    SELECT COUNT(*)
    INTO v_duplicate
    FROM ENROLLMENTS
    WHERE STUDENT_ID = p_student_id
      AND COURSE_ID = p_course_id;

    IF v_duplicate > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- R3: Check available seats
    v_seats_left := fn_seats_left(p_course_id);

    IF v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- R4: 500-level courses require GPA >= 3.0
    IF REGEXP_LIKE(v_course_code, '(^|[^0-9])5[0-9]{2}([^0-9]|$)')
       AND (v_student_gpa IS NULL OR v_student_gpa < 3.0) THEN

        RETURN 'GPA TOO LOW';
    END IF;

    -- All enrollment conditions passed
    RETURN 'OK';

END;
/