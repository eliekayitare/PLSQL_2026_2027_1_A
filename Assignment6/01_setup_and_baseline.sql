-- ============================================================
-- FILE : 01_setup_and_baseline.sql
-- Phase : Phase 0 - Setup and SQL Baseline
-- Author: Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================

CREATE TABLE ENROLLMENT_AUDIT (
  audit_id       NUMBER PRIMARY KEY,
  enrollment_id  NUMBER,
  student_id     NUMBER,
  course_id      NUMBER,
  action         CHAR(1) CHECK (action IN ('I','U','D')),
  old_status     VARCHAR2(20),
  new_status     VARCHAR2(20),
  old_score      NUMBER,
  new_score      NUMBER,
  old_grade      VARCHAR2(2),
  new_grade      VARCHAR2(2),
  changed_by     VARCHAR2(30) DEFAULT USER,
  changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP
);

CREATE SEQUENCE ENROLLMENT_AUDIT_SEQ START WITH 1 INCREMENT BY 1 NOCACHE;

SELECT e.enrollment_id,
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
FROM   ENROLLMENTS e
JOIN   STUDENTS s ON s.student_id = e.student_id
JOIN   COURSES  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    e.grade <> CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END;

SELECT c.course_id, c.course_code, c.max_students, COUNT(e.enrollment_id) AS active_count
FROM   COURSES c
JOIN   ENROLLMENTS e ON e.course_id = c.course_id AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;

SELECT student_id, first_name, last_name, email
FROM   STUDENTS
WHERE  email <> LOWER(email)
OR     first_name <> INITCAP(first_name)
OR     last_name  <> INITCAP(last_name);