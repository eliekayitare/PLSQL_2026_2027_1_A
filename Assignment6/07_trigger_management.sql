-- Phase 5.2 : Trigger management
-- ============================================================
SET SERVEROUTPUT ON

-- 1. All my triggers
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

-- 2. Disable audit trigger, change a row, prove no audit row, roll back, re-enable
ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT 'before update' AS moment, COUNT(*) AS audit_rows_for_enrollment_1
FROM   enrollment_audit WHERE enrollment_id = 1;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT 'after update (trigger disabled)' AS moment, COUNT(*) AS audit_rows_for_enrollment_1
FROM   enrollment_audit WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Everything VALID and ENABLED
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('TRIGGER','PACKAGE','PACKAGE BODY')
AND    (object_name LIKE 'TRG\_%' ESCAPE '\' OR object_name IN ('TRG_SUPPORT_PKG','REPORT_PKG'))
ORDER  BY object_type, object_name;

SELECT trigger_name, status FROM user_triggers ORDER BY trigger_name;

-- Phase 0 baseline queries again (copy of 01_setup_and_baseline.sql)
SELECT e.enrollment_id, s.first_name || ' ' || s.last_name AS student_name,
       c.course_code, e.score, e.grade AS stored_grade,
       CASE WHEN ROUND(e.score*2)/2 >= 90 THEN 'A' WHEN ROUND(e.score*2)/2 >= 80 THEN 'B'
            WHEN ROUND(e.score*2)/2 >= 70 THEN 'C' WHEN ROUND(e.score*2)/2 >= 60 THEN 'D'
            ELSE 'F' END AS correct_grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade,'~') <> CASE WHEN ROUND(e.score*2)/2 >= 90 THEN 'A'
                                WHEN ROUND(e.score*2)/2 >= 80 THEN 'B'
                                WHEN ROUND(e.score*2)/2 >= 70 THEN 'C'
                                WHEN ROUND(e.score*2)/2 >= 60 THEN 'D' ELSE 'F' END
ORDER  BY e.enrollment_id;

SELECT c.course_id, c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c JOIN enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email <> LOWER(email)
OR     first_name <> INITCAP(TRIM(first_name))
OR     last_name  <> INITCAP(TRIM(last_name));
