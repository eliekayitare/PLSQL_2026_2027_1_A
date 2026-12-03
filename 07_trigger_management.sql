-- =====================================================================
-- INSY 8311 - Assignment 6 : Guarding the Registrar Data (Triggers)
-- Script  : 07_trigger_management.sql   (Phase 5.2)
-- Author  : Umubyeyi Alida | ID: 26459
-- Purpose : DBA script - list, disable/enable and check the triggers.
-- Note    : ALTER TRIGGER is DDL, so it COMMITs any pending work first.
--           Run this only AFTER 06_go_live_test.sql has finished and
--           rolled back, never in the middle of a test transaction.
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

VARIABLE g_audit_start NUMBER

-- 1) All triggers with their table, type, event and status
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

-- 2) Disable the audit trigger and prove no audit row is written
ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';

BEGIN
   SELECT NVL(MAX(audit_id), 0) INTO :g_audit_start FROM enrollment_audit;
END;
/

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_written      -- expected 0
FROM   enrollment_audit
WHERE  audit_id > :g_audit_start;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3) Every trigger and the support package: VALID and ENABLED
SELECT o.object_name, o.object_type, o.status AS validity, t.status AS enabled_status
FROM   user_objects o
       LEFT JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE  o.object_type = 'TRIGGER'
OR     o.object_name = 'TRG_SUPPORT_PKG'
ORDER  BY o.object_type, o.object_name;

-- 4) The three Phase 0 baseline queries again

-- (a) Grade mismatches
SELECT *
FROM  (SELECT e.enrollment_id,
              s.first_name || ' ' || s.last_name AS student_name,
              c.course_code,
              e.score,
              e.grade                            AS stored_grade,
              CASE
                 WHEN e.score >= 90 THEN 'A'
                 WHEN e.score >= 80 THEN 'B'
                 WHEN e.score >= 70 THEN 'C'
                 WHEN e.score >= 60 THEN 'D'
                 ELSE 'F'
              END                                AS correct_grade
       FROM   enrollments e
              JOIN students s ON s.student_id = e.student_id
              JOIN courses  c ON c.course_id  = e.course_id
       WHERE  e.score IS NOT NULL)
WHERE  NVL(stored_grade, '?') != correct_grade
ORDER  BY enrollment_id;

-- (b) Capacity check
SELECT c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c
       JOIN enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER  BY c.course_code;

-- (c) Formatting check
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      != LOWER(email)
OR     first_name != INITCAP(first_name)
OR     last_name  != INITCAP(last_name)
ORDER  BY student_id;
