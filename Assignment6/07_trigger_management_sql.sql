-- =============================================================================
-- FILE: 07_trigger_management.sql
-- Phase 5.2: Trigger inventory, disable/enable audit test, validity & baseline
-- Run ONLY after 06_go_live_test.sql has rolled back.
-- Author: Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT === 1. Trigger inventory from USER_TRIGGERS ===
SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers
 WHERE trigger_name IN (
       'TRG_STUDENTS_VALIDATE',
       'TRG_ENROLLMENTS_BEFORE_INSERT',
       'TRG_ENROLLMENTS_SCORE',
       'TRG_COURSES_PROTECT',
       'TRG_ENROLLMENTS_AUDIT',
       'TRG_STUDENTS_STATUS_CASCADE',
       'TRG_ENROLLMENTS_CAPACITY',
       'TRG_ENROLLMENTS_MAINTENANCE'
 )
 ORDER BY table_name, trigger_name;

PROMPT === 2. Disable trg_enrollments_audit, test UPDATE, ROLLBACK, re-enable ===
VARIABLE management_since TIMESTAMP

ALTER TRIGGER trg_enrollments_audit DISABLE;

BEGIN
    SELECT SYSTIMESTAMP INTO :management_since FROM dual;
END;
/

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
  FROM enrollment_audit
 WHERE enrollment_id = 1
   AND changed_at >= :management_since;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

PROMPT === 3. Confirm all triggers ENABLED and packages VALID ===
SELECT trigger_name, status
  FROM user_triggers
 WHERE trigger_name IN (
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

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG', 'REG_UTIL_PKG', 'REG_CONSTANTS_PKG')
   AND object_type IN ('PACKAGE', 'PACKAGE BODY')
 ORDER BY object_name, object_type;

PROMPT === 4. Re-run Phase 0 baseline queries ===
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           WHEN e.score IS NOT NULL THEN 'F'
       END AS correct_grade
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses c  ON c.course_id  = e.course_id
 WHERE e.score IS NOT NULL
   AND NVL(e.grade, '#') <> CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE 'F'
       END
 ORDER BY e.enrollment_id;

SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments
  FROM courses c
  LEFT JOIN enrollments e ON e.course_id = c.course_id
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(CASE WHEN e.status = 'Active' THEN 1 END) > c.max_students;

SELECT student_id,
       first_name,
       last_name,
       email
  FROM students
 WHERE email <> LOWER(email)
    OR first_name <> INITCAP(TRIM(first_name))
    OR last_name  <> INITCAP(TRIM(last_name))
 ORDER BY student_id;