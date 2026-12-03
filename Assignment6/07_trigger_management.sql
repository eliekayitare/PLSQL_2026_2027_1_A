-- ============================================================
-- FILE : 07_trigger_management.sql
-- Phase : Phase 5 - Trigger Management
-- Author: Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================

SET SERVEROUTPUT ON;

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   USER_TRIGGERS
WHERE  trigger_name IN (
  'TRG_STUDENTS_VALIDATE',
  'TRG_ENROLLMENTS_BEFORE_INSERT',
  'TRG_ENROLLMENTS_SCORE',
  'TRG_COURSES_PROTECT',
  'TRG_ENROLLMENTS_AUDIT',
  'TRG_STUDENTS_STATUS_CASCADE',
  'TRG_ENROLLMENTS_CAPACITY',
  'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;

ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_for_1
FROM   ENROLLMENT_AUDIT
WHERE  enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT object_name, object_type, status
FROM   USER_OBJECTS
WHERE  object_name IN (
  'TRG_STUDENTS_VALIDATE','TRG_ENROLLMENTS_BEFORE_INSERT','TRG_ENROLLMENTS_SCORE',
  'TRG_COURSES_PROTECT','TRG_ENROLLMENTS_AUDIT','TRG_STUDENTS_STATUS_CASCADE',
  'TRG_ENROLLMENTS_CAPACITY','TRG_ENROLLMENTS_MAINTENANCE','TRG_SUPPORT_PKG'
)
ORDER BY object_name;

SELECT status FROM USER_TRIGGERS
WHERE  trigger_name IN (
  'TRG_STUDENTS_VALIDATE','TRG_ENROLLMENTS_BEFORE_INSERT','TRG_ENROLLMENTS_SCORE',
  'TRG_COURSES_PROTECT','TRG_ENROLLMENTS_AUDIT','TRG_STUDENTS_STATUS_CASCADE',
  'TRG_ENROLLMENTS_CAPACITY','TRG_ENROLLMENTS_MAINTENANCE'
);

SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score, e.grade AS stored_grade,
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