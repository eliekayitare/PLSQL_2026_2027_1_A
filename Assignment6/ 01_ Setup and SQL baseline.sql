-- Phase 0 : Setup and SQL baseline
-- Author  : MUGISHA DAVID ID: 28351
-- ============================================================
SET SERVEROUTPUT ON

-- 0.1 Audit table + sequence
CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE;

CREATE TABLE enrollment_audit (
  audit_id       NUMBER        CONSTRAINT pk_enrollment_audit PRIMARY KEY,
  enrollment_id  NUMBER,
  student_id     NUMBER,
  course_id      NUMBER,
  action         CHAR(1)       NOT NULL
                 CONSTRAINT ck_audit_action CHECK (action IN ('I','U','D')),
  old_status     VARCHAR2(20),
  new_status     VARCHAR2(20),
  old_score      NUMBER(5,1),
  new_score      NUMBER(5,1),
  old_grade      CHAR(1),
  new_grade      CHAR(1),
  changed_by     VARCHAR2(30)  DEFAULT USER,
  changed_at     TIMESTAMP     DEFAULT SYSTIMESTAMP
);
-- NOTE: make the types of old_/new_ columns identical to ENROLLMENTS.

-- 0.2 Baseline queries (re-run at the end in 07_trigger_management.sql)

-- Q1: grade mismatches
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
            WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
            WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
            WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
            ELSE 'F' END AS correct_grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '~') <> CASE WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
                                 WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
                                 WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
                                 WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
                                 ELSE 'F' END
ORDER  BY e.enrollment_id;

-- Q2: capacity check (empty result is a valid answer)
SELECT c.course_id, c.course_code, c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

-- Q3: formatting check
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(TRIM(first_name))
OR     last_name  <> INITCAP(TRIM(last_name));