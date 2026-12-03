File: 07_trigger_management.sql
-- Phase 5.2: Trigger inspection, temporary disable/test, and baseline re-check
-- ============================================================================
author:murisa francine
SET SERVEROUTPUT ON 

-- 1. List triggers with table
SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY trigger_name;

-- 2.
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_during_disabled
FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Verify triggers and packages are VALID and ENABLED
SELECT trigger_name, status
FROM user_triggers
ORDER BY trigger_name;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('TRG_SUPPORT_PKG', 'REG_UTIL_PKG', 'REPORT_PKG', 'REG_CONSTANTS_PKG', 'REGISTRAR_PKG')
ORDER BY object_name, object_type;

-- 4. Re-run Phase 0 baseline queries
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
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '!') <> CASE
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
    c.max_students,
    COUNT(e.enrollment_id) AS active_count
FROM courses c
JOIN enrollments e
  ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE first_name <> INITCAP(first_name)
   OR last_name  <> INITCAP(last_name)
   OR (email IS NOT NULL AND email <> LOWER(email))
ORDER BY student_id;

