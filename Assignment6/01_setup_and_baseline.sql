Phase 0: Setup and SQL Baseline  


 0.1  The audit table.



-- =========================================================
-- PHASE 0.1: CREATE AUDIT TABLE
-- Purpose: Store the old and new values of every enrollment
-- INSERT, UPDATE and DELETE operation.

-- =========================================================


-- CREATE ENROLLMENT_AUDIT TABLE

CREATE TABLE ENROLLMENT_AUDIT (
    audit_id       NUMBER PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,
    action         CHAR(1) CHECK (action IN ('I', 'U', 'D')),
    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),
    old_score      NUMBER(5,2),
    new_score      NUMBER(5,2),
    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),
    changed_by     VARCHAR2(30) DEFAULT USER,
    changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP
);



 VERIFY TABLE

DESC ENROLLMENT_AUDIT;



 VERIFY SEQUENCE

SELECT sequence_name
FROM USER_SEQUENCES
WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';






0.2  SQL baseline (recap of SQL).


• Grade mismatches:  



-- =========================================================
-- QUERY 1: GRADE MISMATCHES
-- Purpose:
-- Identify graded enrollments whose stored grade
-- does not match the correct grade calculated from score.
-- Rule: R5 - Letter grade is derived from the score.
-- Author     : Gisele Dushimimana | ID : 26710
-- =========================================================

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
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.grade IS NOT NULL
  AND e.score IS NOT NULL
  AND e.grade <> CASE
                    WHEN e.score >= 90 THEN 'A'
                    WHEN e.score >= 80 THEN 'B'
                    WHEN e.score >= 70 THEN 'C'
                    WHEN e.score >= 60 THEN 'D'
                    ELSE 'F'
                 END
ORDER BY e.enrollment_id;

## Capacity check: 



-- =========================================================
-- QUERY 2: COURSE CAPACITY CHECK
-- Purpose: Identify courses whose number of Active enrollments
-- exceeds their maximum allowed student capacity.
-- Rule: R4 - Active enrollments must never exceed max_students.
-- Author     : Gisele Dushimimana | ID : 26710
-- =========================================================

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
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;






• Formatting check:


-- =========================================================
-- QUERY 3: STUDENT FORMATTING CHECK
-- Purpose: Identify students whose first name or last name
-- is not in proper case, or whose email is not
-- stored in lowercase.
-- Rule: R1 - Student names must be trimmed and stored in proper case (INITCAP).
-- Email addresses must be stored in lowercase.
-- Author     : Gisele Dushimimana  |  ID : 26710
-- =========================================================

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR email <> LOWER(email)
ORDER BY student_id;