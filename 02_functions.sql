--Phase 1: Helper Functions

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : Eric Kayihura | ID: 29719
-- ===========================================

CREATE OR REPLACE FUNCTION fn_letter_grade(
    p_score IN NUMBER
    ) return varchar2
    is
begin
    if p_score is null then
        return null;
    elsif p_score>=90 then
        return 'A';
    elsif p_score>=80 and p_score < 90 then
        return 'B';  
    elsif p_score>=70 and p_score<80 then
        return 'C';
    elsif p_score>=60 and p_score<70 then
        return 'D';
    else
        return 'F';
    end if;
end;
/
    

--================================================
--FUNCTION: fn_student_name
--Purpose : Returns the full name of a student or 'Unknown student' if not found
--Params  : p_student_id IN students.student_id%TYPE
--Returns : VARCHAR2 (Full name or 'Unknown student')
--Rules   : None
--Author  : Eric Kayihura  ID: 29719
--================================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN number
) return varchar2
IS
    v_full_name varchar2(150);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_full_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_full_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/


--================================================
--FUNCTION: fn_seats_left
--Purpose : Calculates remaining seats for a course
--Params  : p_course_id IN courses.course_id%TYPE
--Returns : NUMBER (remaining seats, or NULL if course not found)
--Rules   : R3
--Author  : Eric Kayihura  ID: 29719
--================================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
    v_max_students courses.max_students%TYPE;
    v_active_enrollments NUMBER;
BEGIN
    -- Check if course exists and get its maximum capacity
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    -- Count active enrollments for this course
    SELECT COUNT(*)
    INTO v_active_enrollments
    FROM enrollments
    WHERE course_id = p_course_id
      AND status = 'Active';
      
    RETURN v_max_students - v_active_enrollments;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

/*
================================================
FUNCTION: fn_student_average
Purpose : Calculates the average of a student's graded scores
Params  : p_student_id IN students.student_id%TYPE
Returns : NUMBER (average rounded to 2 decimal places, or NULL if no scores)
Rules   : R7
Author  : Eric Kayihura  ID: 29719
================================================
*/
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

/*
================================================
FUNCTION: fn_can_enroll
Purpose : Validates whether a student is eligible to enroll in a course
Params  : p_student_id IN students.student_id%TYPE
          p_course_id  IN courses.course_id%TYPE
Returns : VARCHAR2 ('OK' or the first failing reason string)
Rules   : R1, R2, R3, R4
Author  : Eric Kayihura  ID: 29719
================================================
*/
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_seats_left  NUMBER;
    v_count       NUMBER;
BEGIN
    -- 1. Check if student exists (fetch status and GPA)
    BEGIN
        SELECT status, NVL(gpa, 0)
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- 2. Rule R1: Only 'Active' students may enroll
    IF v_status != 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3. Check if course exists (fetch course code)
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4. Rule R2: Prevent duplicate enrollment in the same course
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5. Rule R3: Course capacity check using fn_seats_left
    v_seats_left := fn_seats_left(p_course_id);
    IF v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6. Rule R4: 500-level courses require a GPA of at least 3.0
    -- Identifies 500-level codes where the first digit of the course number is 5 (e.g. CS501)
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5' AND v_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    -- 7. All checks passed
    RETURN 'OK';
END fn_can_enroll;
/


/*
================================================================================
SCRIPT SECTION : Phase 1 Helper Functions Verification
PURPOSE        : Executes a single unified SELECT query calling all five helper 
                 functions (fn_student_name, fn_seats_left, fn_letter_grade, 
                 fn_student_average, and fn_can_enroll) on real database rows
                 to prove purity and compatibility with SQL statements (Rule R9).
TESTED OBJECTS : fn_letter_grade, fn_student_name, fn_seats_left, 
                 fn_student_average, fn_can_enroll
AUTHOR         : Eric Kayihura
STUDENT ID     : 29719
================================================================================
*/
SELECT 
    s.student_id,
    fn_student_name(s.student_id) AS student_name,
    c.course_code,
    fn_seats_left(c.course_id) AS seats_left,
    e.score AS raw_score,
    fn_letter_grade(e.score) AS letter_grade,
    fn_student_average(s.student_id) AS student_avg,
    fn_can_enroll(s.student_id, c.course_id) AS enrollment_check
FROM 
    students s
    JOIN enrollments e ON s.student_id = e.student_id
    JOIN courses c     ON e.course_id = c.course_id
WHERE 
    ROWNUM <= 5;