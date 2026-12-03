--------------------------------------------------------------------------------
-- Script: 07_trigger_management.sql
-- Purpose: Inspect triggers, test disabling/enabling trg_enrollments_audit,
--          verify object validity, and re-run Phase 0 baseline queries
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;
SET LINESIZE 200;
SET PAGESIZE 100;

-- 1. List triggers from USER_TRIGGERS
SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;

-- 2. Disable trg_enrollments_audit, run update on enrollment 1, verify 0 audit rows, ROLLBACK, re-enable
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Verify all triggers and packages are VALID and ENABLED
SELECT
    trigger_name,
    table_name,
    status
FROM user_triggers
ORDER BY trigger_name;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name IN (
    'TRG_SUPPORT_PKG', 'REG_UTIL_PKG', 'REPORT_PKG',
    'TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY object_type, object_name;

-- 4. Re-run Phase 0 baseline queries
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score IS NULL THEN NULL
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
  AND NVL(e.grade, '?') <> CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
      END
ORDER BY e.enrollment_id;

SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name)
ORDER BY student_id;