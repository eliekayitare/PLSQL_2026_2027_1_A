
SET SERVEROUTPUT ON;
SET LINESIZE 200;
SET PAGESIZE 100;

PROMPT ========================================
PROMPT PHASE 6 - TRIGGER MANAGEMENT
PROMPT ========================================

-- STEP 1: Display all triggers and their status
PROMPT STEP 1: CURRENT TRIGGER STATUS

SELECT trigger_name, status, trigger_type, triggering_event
FROM user_triggers
ORDER BY trigger_name;

-- STEP 2: Disable the enrollment audit trigger
PROMPT STEP 2: DISABLE AUDIT TRIGGER

ALTER TRIGGER trg_enrollments_audit DISABLE;

-- STEP 3: Count audit records before the test
PROMPT STEP 3: AUDIT RECORDS BEFORE UPDATE

SELECT COUNT(*) AS audit_records_before
FROM enrollment_audit;

-- STEP 4: Update an existing enrollment
-- The score trigger should still calculate the grade.
PROMPT STEP 4: UPDATE ENROLLMENT 76

UPDATE enrollments
SET score = 90.5
WHERE enrollment_id = 76;

SELECT enrollment_id, score, grade, status
FROM enrollments
WHERE enrollment_id = 76;

-- STEP 5: Verify that no audit record was created
PROMPT STEP 5: VERIFY NO AUDIT RECORD

SELECT COUNT(*) AS audit_records_after
FROM enrollment_audit
WHERE enrollment_id = 76;

-- STEP 6: Roll back the test update
PROMPT STEP 6: ROLLBACK TEST UPDATE

ROLLBACK;

SELECT enrollment_id, score, grade, status
FROM enrollments
WHERE enrollment_id = 76;

-- STEP 7: Re-enable the audit trigger
PROMPT STEP 7: ENABLE AUDIT TRIGGER

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- STEP 8: Verify all triggers are enabled
PROMPT STEP 8: FINAL TRIGGER STATUS

SELECT trigger_name, status
FROM user_triggers
ORDER BY trigger_name;

-- STEP 9: Verify packages are valid
PROMPT STEP 9: PACKAGE STATUS

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG')
ORDER BY object_name, object_type;

PROMPT ========================================
PROMPT PHASE 6 COMPLETED
PROMPT ========================================
