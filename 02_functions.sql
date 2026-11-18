-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : ntwari prince  | ID: 20251SEN295
-- ===========================================

CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER ) RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    END IF;

    RETURN CASE
               WHEN p_score >= 90 THEN 'A'
               WHEN p_score >= 80 THEN 'B'
               WHEN p_score >= 70 THEN 'C'
               WHEN p_score >= 60 THEN 'D'
               ELSE 'F'
           END;
END fn_letter_grade;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns the first and last name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 'First Last', or 'Unknown student'
--           when the ID does not exist
-- Rules   : none
-- Author  : Gusenga Arnold | ID: 29820
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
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
-- Purpose : seats still available in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students minus Active enrollments),
--           or NULL when the course does not exist
-- Rules   : R3
-- Author  : Gusenga Arnold | ID: 29820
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
    AND    status    = 'Active';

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
-- Returns : NUMBER rounded to 2 decimals, or NULL
--           when the student has no graded course
-- Rules   : R7 (average part)
-- Author  : Gusenga Arnold | ID: 29820
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
    INTO   v_avg
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    score IS NOT NULL;

    RETURN v_avg;   -- AVG over zero rows is NULL, no exception needed
END fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 'OK' or the first failing rule:
--           STUDENT NOT FOUND, STUDENT NOT ACTIVE,
--           COURSE NOT FOUND, ALREADY ENROLLED,
--           COURSE FULL, GPA TOO LOW
-- Rules   : R1, R2, R3, R4
-- Author  : Gusenga Arnold | ID: 29820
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
    -- 1. student exists?
    BEGIN
        SELECT status, gpa
        INTO   v_status, v_gpa
        FROM   students
        WHERE  student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- 2. R1: student must be Active
    IF v_status IS NULL OR v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3. course exists?
    BEGIN
        SELECT course_code
        INTO   v_code
        FROM   courses
        WHERE  course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4. R2: not already enrolled
    SELECT COUNT(*)
    INTO   v_count
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5. R3: seats left (reuse fn_seats_left)
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6. R4: 500-level courses need GPA >= 3.0
    IF REGEXP_SUBSTR(v_code, '[0-9]') = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- Proof SELECTs

SELECT enrollment_id, score, fn_letter_grade(score) AS grade
FROM   enrollments;

SELECT student_id, fn_student_name(student_id) AS full_name
FROM   students;

SELECT course_code, fn_seats_left(course_id) AS seats_left
FROM   courses;

SELECT student_id, fn_student_average(student_id) AS avg_score
FROM   students;

SELECT student_id, fn_can_enroll(student_id, 103) AS can_enroll_103
FROM   students;

-- one query calls all five functions on real rows.
SELECT  s.student_id,
        fn_student_name(s.student_id)         AS full_name,
        fn_student_average(s.student_id)      AS avg_score,
        fn_can_enroll(s.student_id, 103)      AS can_enroll_103,
        fn_seats_left(103)                    AS seats_left_103,
        fn_letter_grade(fn_student_average(s.student_id)) AS avg_grade
FROM   students s;
