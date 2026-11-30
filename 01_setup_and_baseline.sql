-- ===========================================
-- Phase 0: Setup and SQL Baseline
-- Assignment 6: Guarding the Registrar Data
-- Name:Eric Kayihura ID:29719
-- ===========================================
-- PHASE 0.1: CREATE ENROLLMENT_AUDIT


CREATE TABLE ENROLLMENT_AUDIT (
    audit_id       NUMBER PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,
    action         CHAR(1)
                   CONSTRAINT chk_audit_action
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

-- ===========================================
-- CREATE AUDIT SEQUENCE
-- ===========================================

CREATE SEQUENCE ENROLLMENT_AUDIT_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;
--==============================================================================
-- PHASE 0.2 - QUERY 1

-- Find grade mismatches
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
WHERE e.score IS NOT NULL
  AND NVL(e.grade, 'X') <>
      CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          ELSE 'F'
      END
ORDER BY e.enrollment_id;

-- Find courses exceeding their maximum capacity

SELECT c.course_id, c.course_code, c.course_name, c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments FROM courses c
    JOIN enrollments e ON c.course_id = e.course_id
    WHERE e.status = 'Active' GROUP BY c.course_id, c.course_code,
    c.course_name, c.max_students HAVING COUNT(e.enrollment_id) > c.max_students
    ORDER BY active_enrollments DESC;

-- Find student formatting problems

SELECT student_id, first_name, last_name, email FROM students
    WHERE first_name <> TRIM(INITCAP(first_name))
    OR last_name <> TRIM(INITCAP(last_name))
   OR email <> LOWER(email) ORDER BY student_id;