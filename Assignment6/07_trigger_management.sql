
-- ============================================================
-- Assignment 6: Trigger Management and Final Verification
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- Group: A
-- Schema: DESIREE
-- Database: XEPDB1
-- File: 07_trigger_management.sql
--
-- Purpose:
-- 1. Verify trigger disable/enable behavior.
-- 2. Confirm audit logging is stopped while disabled.
-- 3. Confirm audit logging resumes when enabled.
-- 4. Verify all required triggers and packages.
-- 5. Recheck the original database baseline.
-- ============================================================

SET SERVEROUTPUT ON;

PROMPT ==========================================
PROMPT TEST 1: DISABLE THE AUDIT TRIGGER
PROMPT ==========================================

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

PROMPT ==========================================
PROMPT TEST 2: VERIFY AUDITING IS DISABLED
PROMPT ==========================================

SAVEPOINT audit_disabled_test;

UPDATE enrollments
SET status = status
WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
FROM enrollment_audit
WHERE enrollment_id = 1;

PROMPT Expected audit rows: 0

ROLLBACK TO audit_disabled_test;

PROMPT Test update rolled back.

PROMPT ==========================================
PROMPT TEST 3: RE-ENABLE THE AUDIT TRIGGER
PROMPT ==========================================

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

PROMPT ==========================================
PROMPT TEST 4: VERIFY AUDITING IS RESTORED
PROMPT ==========================================

SAVEPOINT audit_enabled_test;

UPDATE enrollments
SET status = status
WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_enabled
FROM enrollment_audit
WHERE enrollment_id = 1;

PROMPT Expected audit rows: 1

ROLLBACK TO audit_enabled_test;

PROMPT Test update and audit record rolled back.

PROMPT ==========================================
PROMPT TEST 5: VERIFY ALL REQUIRED TRIGGERS
PROMPT ==========================================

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

PROMPT Expected: 8 triggers, all ENABLED.

SELECT COUNT(*) AS enabled_required_triggers
FROM user_triggers
WHERE status = 'ENABLED'
  AND trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
);

PROMPT Expected enabled required triggers: 8.

PROMPT ==========================================
PROMPT TEST 6: VERIFY REQUIRED PACKAGES
PROMPT ==========================================

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND object_name IN (
      'TRG_SUPPORT_PKG',
      'REG_UTIL_PKG',
      'REPORT_PKG'
  )
ORDER BY object_name, object_type;

PROMPT Expected: All six package objects VALID.

PROMPT ==========================================
PROMPT TEST 7: VERIFY ORIGINAL ENROLLMENT COUNT
PROMPT ==========================================

SELECT COUNT(*) AS enrollment_count
FROM enrollments;

PROMPT Expected: 75.

PROMPT ==========================================
PROMPT TEST 8: VERIFY ORIGINAL STUDENT COUNT
PROMPT ==========================================

SELECT COUNT(*) AS student_count
FROM students;

PROMPT Expected: 50.

PROMPT ==========================================
PROMPT TEST 9: VERIFY ORIGINAL COURSE CAPACITY
PROMPT ==========================================

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

PROMPT Expected course 115 capacity: 35.

PROMPT ==========================================
PROMPT TEST 10: VERIFY ORIGINAL GRADE MISMATCHES
PROMPT ==========================================

SELECT COUNT(*) AS grade_mismatch_count
FROM enrollments
WHERE score IS NOT NULL
  AND NVL(grade, '#') <>
      CASE
          WHEN score >= 90 THEN 'A'
          WHEN score >= 80 THEN 'B'
          WHEN score >= 70 THEN 'C'
          WHEN score >= 60 THEN 'D'
          ELSE 'F'
      END;

PROMPT Expected baseline: 13.

PROMPT ==========================================
PROMPT TEST 11: VERIFY COURSE CAPACITY CONSTRAINT
PROMPT ==========================================

SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
LEFT JOIN enrollments e
    ON e.course_id = c.course_id
   AND UPPER(e.status) = 'ACTIVE'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;

PROMPT Expected: no rows.

PROMPT ==========================================
PROMPT TEST 12: VERIFY STUDENT FORMATTING
PROMPT ==========================================

SELECT student_id, first_name, last_name, email, status
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR email <> LOWER(TRIM(email));

PROMPT Expected: no rows.

PROMPT ==========================================
PROMPT TEST 13: VERIFY AUDIT TABLE IS EMPTY
PROMPT ==========================================

SELECT COUNT(*) AS audit_record_count
FROM enrollment_audit;

PROMPT Expected: 0.

PROMPT ==========================================
PROMPT PHASE 6 COMPLETE
PROMPT ==========================================
