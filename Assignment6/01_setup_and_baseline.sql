-- =========================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- Course    : INSY 8311 - Database Development with PL/SQL
-- Student   : Alaa Faheem Saeed Balhusn
-- Student ID: 28530
-- Phase     : 0 - Setup and SQL Baseline
-- File      : 01_setup_and_baseline.sql
-- Purpose   : Create the enrollment audit table and sequence,
--             and check the initial database data quality.
-- =========================================================


-- PHASE 0.1: CREATE AUDIT TABLE
CREATE TABLE ENROLLMENT_AUDIT (
    audit_id       NUMBER PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,
    action         CHAR(1)
                   CHECK (action IN ('I', 'U', 'D')),
    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),
    old_score      NUMBER(5,2),
    new_score      NUMBER(5,2),
    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),
    changed_by     VARCHAR2(30) DEFAULT USER,
    changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- PHASE 0.1: CREATE AUDIT SEQUENCE
CREATE SEQUENCE ENROLLMENT_AUDIT_SEQ
START WITH 1
INCREMENT BY 1;

-- PHASE 0.1: VERIFY AUDIT OBJECTS
DESC ENROLLMENT_AUDIT;

SELECT sequence_name
FROM user_sequences
WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
--============================================

-- PHASE 0.2: BASELINE QUERIES
-- 1. Grade mismatches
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
        WHEN e.score < 60 THEN 'F'
        ELSE NULL
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.grade IS NOT NULL
  AND (
        e.grade <> CASE
            WHEN e.score >= 90 THEN 'A'
            WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C'
            WHEN e.score >= 60 THEN 'D'
            WHEN e.score < 60 THEN 'F'
            ELSE NULL
        END
        OR e.score IS NULL
      )
ORDER BY e.enrollment_id;
-- 2. Capacity check
SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;
-- 3. Student formatting check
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
--=================================================
--END OF PHASE 0
--=================================================