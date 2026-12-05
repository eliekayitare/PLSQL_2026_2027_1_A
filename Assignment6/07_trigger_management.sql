SET SERVEROUTPUT ON;

-- ===========================================
-- TRIGGER MANAGEMENT (Phase 5.2)
-- Purpose : administrator script: list, disable/enable, validate and re-measure
-- Rules   : R7 (audit trigger demonstration)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- Run this only after the Go-Live test. ALTER TRIGGER is DDL, and DDL commits the session's
-- pending changes first, which is why this script is kept apart from the Go-Live test.

-- 1. All triggers of the project with their table, type, event and status
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER BY table_name, trigger_name;

-- 2. Disable the audit trigger and prove that it stops writing
SELECT COUNT(*) AS audit_rows_for_enrollment_1_before
FROM   enrollment_audit
WHERE  enrollment_id = 1;

ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_for_enrollment_1_while_disabled
FROM   enrollment_audit
WHERE  enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Every trigger and the package must be VALID (compiled) and ENABLED.
-- The package has no enabled/disabled status, so that column is empty for it.
SELECT o.object_name,
       o.object_type,
       o.status AS validity,
       t.status AS enabled_status
FROM   user_objects o
LEFT JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE (o.object_type = 'TRIGGER' AND o.object_name LIKE 'TRG\_%' ESCAPE '\')
   OR (o.object_type IN ('PACKAGE', 'PACKAGE BODY') AND o.object_name = 'TRG_SUPPORT_PKG')
ORDER BY o.object_type, o.object_name;

-- 4. The three Phase 0 baseline queries again.
-- The Go-Live test was rolled back, so the data is as it was at the start of the project.

-- 4(a) Grade mismatches
SELECT m.enrollment_id,
       m.student_name,
       m.course_code,
       m.score,
       m.stored_grade,
       m.correct_grade
FROM  (SELECT e.enrollment_id,
              s.first_name || ' ' || s.last_name AS student_name,
              c.course_code,
              e.score,
              e.grade AS stored_grade,
              CASE WHEN e.score >= 90 THEN 'A'
                   WHEN e.score >= 80 THEN 'B'
                   WHEN e.score >= 70 THEN 'C'
                   WHEN e.score >= 60 THEN 'D'
                   ELSE 'F'
              END AS correct_grade
       FROM   enrollments e
       JOIN   students s ON s.student_id = e.student_id
       JOIN   courses  c ON c.course_id  = e.course_id
       WHERE  e.score IS NOT NULL) m
WHERE  NVL(m.stored_grade, '?') <> m.correct_grade
ORDER BY m.enrollment_id;

-- 4(b) Capacity check
SELECT c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
JOIN   enrollments e
       ON e.course_id = c.course_id
      AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- 4(c) Formatting check
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER BY student_id;
