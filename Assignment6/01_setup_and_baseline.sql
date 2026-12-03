
-- =====================================================
-- ASSIGNMENT 6
-- PHASE 0: SETUP AND SQL BASELINE
-- TASK 0.1: CREATE ENROLLMENT_AUDIT
-- Author: Umutoni Hussina
-- ID: 28222
-- =====================================================

-- STEP 1: CREATE THE AUDIT TABLE

CREATE TABLE enrollment_audit AS
SELECT
    CAST(NULL AS NUMBER) AS audit_id,
    enrollment_id,
    student_id,
    course_id,
    CAST(NULL AS CHAR(1)) AS action,
    status AS old_status,
    status AS new_status,
    score AS old_score,
    score AS new_score,
    grade AS old_grade,
    grade AS new_grade,
    CAST(USER AS VARCHAR2(30)) AS changed_by,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS changed_at
FROM enrollments
WHERE 1 = 0;

-- STEP 2: ADD PRIMARY KEY

ALTER TABLE enrollment_audit
MODIFY (audit_id NOT NULL);

ALTER TABLE enrollment_audit
ADD CONSTRAINT pk_enrollment_audit
PRIMARY KEY (audit_id);

-- STEP 3: ADD ACTION VALIDATION

ALTER TABLE enrollment_audit
ADD CONSTRAINT chk_enrollment_audit_action
CHECK (action IN ('I', 'U', 'D'));

-- STEP 4: SET DEFAULT VALUES

ALTER TABLE enrollment_audit
MODIFY (changed_by DEFAULT USER);

ALTER TABLE enrollment_audit
MODIFY (changed_at DEFAULT SYSTIMESTAMP);

-- STEP 5: CREATE THE SEQUENCE

CREATE SEQUENCE enrollment_audit_seq
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;

-- STEP 6: VERIFY THE TABLE

DESC enrollment_audit;

-- STEP 7: VERIFY THE SEQUENCE

SELECT sequence_name, last_number
FROM user_sequences
WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

-- =====================================================
-- END OF TASK 0.1
-- =====================================================


-- =====================================================
-- TASK 0.2 - QUERY 2: COURSE CAPACITY
-- =====================================================

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;


-- =====================================================
-- TASK 0.2 - QUERY 3: STUDENT FORMATTING
-- =====================================================

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name);



-- =====================================================
-- TASK 0.2 - QUERY 1: GRADE MISMATCHES
-- =====================================================

SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        WHEN e.score IS NOT NULL THEN 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.grade IS NOT NULL
AND e.grade <>
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        WHEN e.score IS NOT NULL THEN 'F'
    END;
