-- ===========================================
-- PHASE 0.1: CREATE AUDIT SEQUENCE
-- Purpose : Generates unique audit IDs
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================
CREATE TABLE ENROLLMENT_AUDIT (
    audit_id NUMBER PRIMARY KEY,
    enrollment_id NUMBER,
    student_id NUMBER,
    course_id NUMBER,
    action CHAR(1) CHECK (action IN ('I', 'U', 'D')),
    old_status VARCHAR2(20),
    new_status VARCHAR2(20),
    old_score NUMBER(5,2),
    new_score NUMBER(5,2),
    old_grade CHAR(1),
    new_grade CHAR(1),
    changed_by VARCHAR2(30) DEFAULT USER,
    changed_at TIMESTAMP DEFAULT SYSTIMESTAMP
);

CREATE SEQUENCE ENROLLMENT_AUDIT_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE;



-- ===========================================
-- PHASE 0.2: QUERY 1 - GRADE MISMATCHES
-- Purpose : Identifies incorrect stored grades
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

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
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE e.score IS NOT NULL
AND NVL(e.grade, '?') <>
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END;


-- ===========================================
-- PHASE 0.2: QUERY 2 - CAPACITY CHECK
-- Purpose : Identifies courses exceeding capacity
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;



-- ===========================================
-- PHASE 0.2: QUERY 3 - FORMATTING CHECK
-- Purpose : Identifies incorrectly formatted student data
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name)
   OR email <> LOWER(email);
