-- ============================================================
-- Assignment 6 - Phase 5.2: Trigger management (for the DBA)
-- Author : Ntwari Bukombe Fiston | ID: 29703
-- Run AFTER 06_go_live_test.sql (ALTER TRIGGER is DDL).
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN trigger_name FORMAT A30
COLUMN table_name FORMAT A14
COLUMN trigger_type FORMAT A20
COLUMN triggering_event FORMAT A32
COLUMN object_name FORMAT A30

PROMPT === 1. All project triggers ===
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT',
                        'TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                        'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
ORDER  BY table_name, trigger_name;

PROMPT === 2. Disable audit trigger, update, check, roll back, re-enable ===
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_for_enrollment_1
FROM   enrollment_audit
WHERE  enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

PROMPT === 3a. Status of every trigger and both packages ===
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                       'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT',
                       'TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                       'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE',
                       'TRG_SUPPORT_PKG', 'REPORT_PKG')
ORDER  BY object_type, object_name;

SELECT trigger_name, status AS enabled_status
FROM   user_triggers
WHERE  trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER  BY trigger_name;

PROMPT === 3b. Phase 0 baseline queries again ===
PROMPT --- Baseline 1: grade mismatches ---
SELECT x.enrollment_id, x.student_name, x.course_code, x.score,
       x.stored_grade, x.correct_grade
FROM (
  SELECT e.enrollment_id,
         s.first_name || ' ' || s.last_name AS student_name,
         c.course_code,
         e.score,
         e.grade AS stored_grade,
         CASE WHEN e.score >= 90 THEN 'A'
              WHEN e.score >= 80 THEN 'B'
              WHEN e.score >= 70 THEN 'C'
              WHEN e.score >= 60 THEN 'D'
              ELSE 'F' END AS correct_grade
  FROM   enrollments e
  JOIN   students s ON s.student_id = e.student_id
  JOIN   courses  c ON c.course_id  = e.course_id
  WHERE  e.score IS NOT NULL
) x
WHERE x.stored_grade IS NULL OR x.stored_grade <> x.correct_grade
ORDER BY x.enrollment_id;

PROMPT --- Baseline 2: courses over capacity ---
SELECT c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

PROMPT --- Baseline 3: formatting problems in STUDENTS ---
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER  BY student_id;
