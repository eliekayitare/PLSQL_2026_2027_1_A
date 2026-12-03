-- ===========================================
-- SCRIPT  : Trigger Management and Final Checks
-- Purpose : Verify trigger status, test audit
--           trigger disable/enable, and confirm
--           final database integrity
-- Author  : Alaa Balhusn | ID: 28530
-- Part    : 5
-- ===========================================
--List trigers
SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
FROM user_triggers
ORDER BY table_name, trigger_name;
--Disable trg_enrollments_audit
ALTER TRIGGER trg_enrollments_audit DISABLE;
SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';
--Test the disabled audit trigger
SAVEPOINT before_audit_test;

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_records
FROM enrollment_audit;

ROLLBACK TO before_audit_test;
--Re-enable the audit trigger
ALTER TRIGGER trg_enrollments_audit ENABLE;
SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';
--Verify all triggers and packages
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
  AND object_name IN (
      'TRG_COURSES_PROTECT',
      'TRG_ENROLLMENTS_AUDIT',
      'TRG_ENROLLMENTS_BEFORE_INSERT',
      'TRG_ENROLLMENTS_CAPACITY',
      'TRG_ENROLLMENTS_MAINTENANCE',
      'TRG_ENROLLMENTS_SCORE',
      'TRG_STUDENTS_STATUS_CASCADE',
      'TRG_STUDENTS_VALIDATE',
      'TRG_SUPPORT_PKG',
      'REPORT_PKG',
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG'
  )
ORDER BY object_type, object_name;
--=======================================
--Final Phase 0 baseline checks
--=======================================
--check 1: Grade mismatches
SELECT COUNT(*) AS grade_mismatches
FROM enrollments
WHERE score IS NOT NULL
  AND grade <> reg_util_pkg.letter_grade(score);
--check 2: course capacity violations
SELECT COUNT(*) AS capacity_violations
FROM courses c
WHERE (
    SELECT COUNT(*)
    FROM enrollments e
    WHERE e.course_id = c.course_id
      AND e.status = 'Active'
) > c.max_students;
--check 3: Final formatting check
SELECT COUNT(*) AS formatting_issues
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR email <> LOWER(TRIM(email))
   OR status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated');
--=======================================
--END OF PHASE 5
--=======================================