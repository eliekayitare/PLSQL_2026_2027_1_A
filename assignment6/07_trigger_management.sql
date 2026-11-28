-- ===========================================
-- SCRIPT : 07_trigger_management.sql (Assignment 6, Phase 5)
-- Purpose: script for the database administrator
--          7.1 list of the triggers
--          7.2 disable the audit trigger, show that nothing is audited, enable it again
--          7.3 status of all triggers and packages, Phase 0 baseline again
-- Author : Irakoze Nicole Promesse | ID: 29185
-- Note   : ALTER TRIGGER is DDL and commits by itself, so nothing may be
--          pending when this script starts. It is not part of the Go-Live test.
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

ROLLBACK;

-- ===================== PART A: 7.1 the triggers =====================
PROMPT === 7.1 Triggers ===
COLUMN trigger_name     FORMAT A30
COLUMN table_name       FORMAT A12
COLUMN trigger_type     FORMAT A16
COLUMN triggering_event FORMAT A28
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER BY table_name, trigger_name;

-- ===================== PART B: 7.2 the audit trigger disabled =====================
PROMPT === 7.2 Audit trigger disabled ===
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_written
FROM   enrollment_audit
WHERE  enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

PROMPT === Audit trigger enabled again: the same update is audited ===
UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_written
FROM   enrollment_audit
WHERE  enrollment_id = 1;

ROLLBACK;

SELECT trigger_name, status FROM user_triggers WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

-- ===================== PART C: 7.3 status and baseline =====================
PROMPT === 7.3 Triggers and packages: status ===
COLUMN object_name FORMAT A24
COLUMN object_type FORMAT A14
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'TRIGGER'
OR     (object_type IN ('PACKAGE', 'PACKAGE BODY')
        AND object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG',
                            'REPORT_PKG', 'TRG_SUPPORT_PKG'))
ORDER BY object_type, object_name;

SELECT (SELECT COUNT(*) FROM user_triggers WHERE status = 'ENABLED') AS enabled_triggers,
       (SELECT COUNT(*) FROM user_triggers WHERE status <> 'ENABLED') AS disabled_triggers,
       (SELECT COUNT(*) FROM user_objects  WHERE status <> 'VALID')   AS invalid_objects
FROM   dual;

PROMPT === 0.2a Grade mismatches ===
COLUMN student_name  FORMAT A20
COLUMN course_code   FORMAT A8
COLUMN stored_grade  FORMAT A12
COLUMN correct_grade FORMAT A13
SELECT enrollment_id, student_name, course_code, score, stored_grade, correct_grade
FROM  (SELECT e.enrollment_id,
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
       FROM   enrollments e
       JOIN   students s ON s.student_id = e.student_id
       JOIN   courses  c ON c.course_id  = e.course_id
       WHERE  e.score IS NOT NULL)
WHERE  NVL(stored_grade, '-') <> correct_grade
ORDER BY enrollment_id;

PROMPT === 0.2b Capacity check ===
SELECT c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

PROMPT === 0.2c Formatting check ===
COLUMN first_name FORMAT A14
COLUMN last_name  FORMAT A14
COLUMN email      FORMAT A34
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(first_name)
OR     last_name  <> INITCAP(last_name)
ORDER BY student_id;