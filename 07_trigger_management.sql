--Phase 5: Go-Live Test and Trigger Management
-- 07_trigger_management.sql
--Author: Eric Kayihura ID:29719
-- SECTION 1: List all triggers

SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
FROM user_triggers
ORDER BY table_name, trigger_name;

-- SECTION 2: Test audit trigger management

-- Record the audit count before the update
SELECT COUNT(*) AS audit_rows_before
FROM enrollment_audit
WHERE enrollment_id = 1;

-- Disable the audit trigger
ALTER TRIGGER trg_enrollments_audit DISABLE;

-- Perform an update
UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

-- Check whether a new audit row was written
SELECT COUNT(*) AS audit_rows_after
FROM enrollment_audit
WHERE enrollment_id = 1;

-- Undo the enrollment update
ROLLBACK;

-- Enable the audit trigger again
ALTER TRIGGER trg_enrollments_audit ENABLE;

-- SECTION 3: Verify all triggers are ENABLED and VALID

SELECT ut.trigger_name,
       ut.status AS enabled_status,
       uo.status AS compilation_status
FROM user_triggers ut
JOIN user_objects uo
  ON uo.object_name = ut.trigger_name
 AND uo.object_type = 'TRIGGER'
ORDER BY ut.trigger_name;

-- Verify packages and package bodies
SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;