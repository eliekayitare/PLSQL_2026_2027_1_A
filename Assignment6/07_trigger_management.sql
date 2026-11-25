-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 6 (Project): Guarding the Registrar Data - Triggers
-- Phase 5 : Trigger management (5 pts)
-- Script  : 07_trigger_management.sql
-- Run as  : lecturer (XEPDB1), after 06_go_live_test.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- Script for the database administrator. ALTER TRIGGER is DDL, so
-- it ends the current transaction with an implicit COMMIT. That is why
-- this script is separate from the Go-Live test, which must end with a
-- ROLLBACK (see README question 2).
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

COLUMN trigger_name FORMAT A32
COLUMN table_name FORMAT A12
COLUMN trigger_type FORMAT A18
COLUMN triggering_event FORMAT A32
COLUMN status FORMAT A9
COLUMN enabled FORMAT A8
COLUMN valid FORMAT A7
COLUMN object_name FORMAT A25
COLUMN object_type FORMAT A15
COLUMN student_name FORMAT A20
COLUMN course_code       FORMAT A11
COLUMN first_name FORMAT A12
COLUMN last_name FORMAT A12
COLUMN email FORMAT A28

-- ============================================================
-- 1. All my triggers: table, type, event and status
-- ============================================================
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM user_triggers
ORDER BY table_name, trigger_name;

-- ============================================================
-- 2. Disable trg_enrollments_audit and show that a change is no
--    longer recorded
-- ============================================================
ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
FROM enrollment_audit
WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- The same change with the trigger enabled again: now ONE audit row
UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_after_enable
FROM enrollment_audit
WHERE enrollment_id = 1;

ROLLBACK;

-- ============================================================
-- 3. Every trigger and the package: VALID and ENABLED
-- ============================================================
SELECT t.trigger_name, t.table_name, t.status AS enabled, o.status AS valid
FROM user_triggers t
JOIN user_objects  o ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
ORDER BY t.table_name, t.trigger_name;

SELECT object_name, object_type, status AS valid
FROM user_objects
WHERE object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG')
ORDER BY object_name, object_type;

SELECT COUNT(*) AS invalid_or_disabled
FROM (SELECT o.object_name
FROM user_objects o
 WHERE  o.object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG')
 AND o.status <> 'VALID'
 UNION ALL
 SELECT t.trigger_name
 FROM user_triggers t
 JOIN user_objects  o ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
 WHERE t.status <> 'ENABLED' OR o.status <> 'VALID');

-- ============================================================
-- 4. The three Phase 0 baseline queries again
-- ============================================================

-- Baseline 1: grade mismatches
SELECT e.enrollment_id,
 s.first_name || ' ' || s.last_name AS student_name, c.course_code,
 e.score, e.grade AS stored_grade,
 CASE
 WHEN e.score >= 90 THEN 'A'
 WHEN e.score >= 80 THEN 'B'
 WHEN e.score >= 70 THEN 'C'
 WHEN e.score >= 60 THEN 'D'
 ELSE 'F'
 END AS correct_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses  c ON c.course_id  = e.course_id
WHERE e.score IS NOT NULL
AND (e.grade IS NULL
 OR e.grade <> CASE
 WHEN e.score >= 90 THEN 'A'
 WHEN e.score >= 80 THEN 'B'
 WHEN e.score >= 70 THEN 'C'
 WHEN e.score >= 60 THEN 'D'
 ELSE 'F'
 END)
ORDER BY e.enrollment_id;

-- Baseline 2: capacity check
SELECT c.course_code, c.max_students, COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- Baseline 3: formatting check
SELECT student_id,
 first_name,
 last_name,
 email
FROM students
WHERE email <> LOWER(email)
OR first_name <> INITCAP(first_name)
OR last_name  <> INITCAP(last_name)
ORDER BY student_id;
