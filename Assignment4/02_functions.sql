-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a numeric score to a letter grade (A-F)
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================

-- 1. fn_letter_grade
CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER) 
RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL THEN RETURN NULL;
    ELSIF p_score >= 90 THEN RETURN 'A';
    ELSIF p_score >= 80 THEN RETURN 'B';
    ELSIF p_score >= 70 THEN RETURN 'C';
    ELSIF p_score >= 60 THEN RETURN 'D';
    ELSE RETURN 'F';
    END IF;
END;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns the first and last name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (Full name, or 'Unknown student')
-- Rules   : None
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================


CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN students.student_id%TYPE) 
RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
    FROM students WHERE student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
END;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates available seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (Max students minus active enrollments)
-- Rules   : R3
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN courses.course_id%TYPE) 
RETURN NUMBER IS
    v_max_students courses.max_students%TYPE;
    v_active_count NUMBER;
BEGIN
    SELECT max_students INTO v_max_students 
    FROM courses WHERE course_id = p_course_id;
    
    SELECT COUNT(*) INTO v_active_count 
    FROM enrollments WHERE course_id = p_course_id AND status = 'Active';
    
    RETURN v_max_students - v_active_count;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates the average of the student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (Average score, 2 decimal places)
-- Rules   : R7
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_average (p_student_id IN students.student_id%TYPE) 
RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) INTO v_avg
    FROM enrollments WHERE student_id = p_student_id AND score IS NOT NULL;
    RETURN v_avg;
END;
/
-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks if a student is eligible to enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK' or the failure reason)
-- Rules   : R1, R2, R3, R4
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================

CREATE OR REPLACE FUNCTION fn_can_enroll (p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE) 
RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_dup    NUMBER;
    v_seats  NUMBER;
BEGIN
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa 
        FROM students WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status != 'Active' THEN RETURN 'STUDENT NOT ACTIVE'; END IF;

    BEGIN
        SELECT course_code INTO v_code 
        FROM courses WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_dup 
    FROM enrollments WHERE student_id = p_student_id AND course_id = p_course_id;
    
    IF v_dup > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;

    v_seats := fn_seats_left(p_course_id);
    IF v_seats <= 0 THEN RETURN 'COURSE FULL'; END IF;

    IF SUBSTR(v_code, 1, 1) = '5' AND v_gpa < 3.0 THEN RETURN 'GPA TOO LOW'; END IF;

    RETURN 'OK';
END;
/

-- Test query for Phase 1
SELECT course_code, 
       fn_seats_left(course_id) AS seats_left,
       fn_can_enroll(1001, course_id) AS can_1001_enroll
FROM   courses
WHERE  ROWNUM <= 5;