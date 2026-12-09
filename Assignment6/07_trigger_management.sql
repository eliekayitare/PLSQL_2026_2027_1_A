-- ===========================================
-- script  : 07_trigger_management
-- purpose : list, enable and disable triggers; verify validity
-- author  : David Iyera
-- id      : 28055
-- ===========================================

SET SERVEROUTPUT ON;

-- List all triggers created for this assignment with their current status
SELECT trigger_name,
       trigger_type,
       triggering_event,
       table_name,
       status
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

-- Enable all triggers (safe to run multiple times)
ALTER TRIGGER trg_students_validate          ENABLE;
ALTER TRIGGER trg_enrollments_before_insert  ENABLE;
ALTER TRIGGER trg_enrollments_score          ENABLE;
ALTER TRIGGER trg_courses_protect            ENABLE;
ALTER TRIGGER trg_enrollments_audit          ENABLE;
ALTER TRIGGER trg_students_status_cascade    ENABLE;
ALTER TRIGGER trg_enrollments_capacity       ENABLE;
ALTER TRIGGER trg_enrollments_maintenance    ENABLE;

-- Confirm all are ENABLED
SELECT trigger_name, status FROM user_triggers
 WHERE trigger_name LIKE 'TRG_%'
 ORDER BY trigger_name;

-- To disable individually during maintenance, uncomment as needed:
-- ALTER TRIGGER trg_enrollments_maintenance DISABLE;
-- ALTER TRIGGER trg_enrollments_capacity    DISABLE;

-- Show any compilation errors for trigger support objects
SELECT name, type, sequence, line, text
  FROM user_errors
 WHERE name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG_AUDIT')
 ORDER BY name, sequence;
