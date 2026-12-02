-- =====================================================================
-- FILE   : 07_trigger_management.sql   (Phase 5, for the DBA)
-- Project: INSY 8311 - Assignment 6 - Guarding the Registrar Data
-- Author : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- Run AFTER 06_go_live_test.sql. ALTER TRIGGER is DDL (implicit commit),
-- which is why this is kept out of the Go-Live test.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN trigger_name FORMAT A32
COLUMN table_name FORMAT A14
COLUMN trigger_type FORMAT A22
COLUMN triggering_event FORMAT A32
COLUMN object_name FORMAT A30

-- 1. All my triggers: table, type, event, status
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT',
                        'TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                        'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
ORDER  BY table_name, trigger_name;

-- 2. Disable the audit trigger, change a row, show that nothing was audited
--    (if enrollment 1 does not exist in your data, pick an id that does)
ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_for_enrollment_1
FROM   enrollment_audit
WHERE  enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- 3. Every trigger and package is VALID and ENABLED
SELECT trigger_name, status AS enabled_status
FROM   user_triggers
WHERE  trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER  BY trigger_name;

SELECT object_name, object_type, status AS valid_status
FROM   user_objects
WHERE  (object_type = 'TRIGGER' AND object_name LIKE 'TRG\_%' ESCAPE '\')
   OR  (object_type IN ('PACKAGE', 'PACKAGE BODY')
        AND object_name IN ('TRG_SUPPORT_PKG', 'REG_UTIL_PKG', 'REPORT_PKG',
                            'REG_CONSTANTS_PKG', 'REGISTRAR_PKG'))
ORDER  BY object_type, object_name;

-- 4. The three Phase 0 baseline queries again

-- Q1: Grade mismatches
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
AND    NVL(e.grade, '~') <> CASE WHEN e.score >= 90 THEN 'A'
                                 WHEN e.score >= 80 THEN 'B'
                                 WHEN e.score >= 70 THEN 'C'
                                 WHEN e.score >= 60 THEN 'D'
                                 ELSE 'F' END
ORDER  BY e.enrollment_id;

-- Q2: Capacity check
SELECT c.course_id, c.course_code, c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

-- Q3: Formatting check
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER  BY student_id;