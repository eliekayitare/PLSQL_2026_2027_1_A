
-- ============================================================
-- FILE: 07_trigger_management.sql
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- AUTHOR: Umutoni Hussina
-- STUDENT ID: 28222
-- ============================================================

-- PHASE 5: TRIGGER MANAGEMENT
-- PURPOSE: Verify trigger status, disable and re-enable
--          the audit trigger, and check object validity.

SET SERVEROUTPUT ON;

PROMPT ====================================
PROMPT 1. LIST ALL TRIGGERS
PROMPT ====================================

SELECT trigger_name, table_name, status
FROM user_triggers
ORDER BY table_name, trigger_name;

PROMPT ====================================
PROMPT 2. DISABLE AUDIT TRIGGER
PROMPT ====================================

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

PROMPT ====================================
PROMPT 3. TEST WHILE AUDIT TRIGGER IS DISABLED
PROMPT ====================================

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_for_enrollment_1
FROM enrollment_audit
WHERE enrollment_id = 1;

ROLLBACK;

PROMPT ====================================
PROMPT 4. RE-ENABLE AUDIT TRIGGER
PROMPT ====================================

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

PROMPT ====================================
PROMPT 5. VERIFY ALL TRIGGERS
PROMPT ====================================

SELECT trigger_name, status
FROM user_triggers
ORDER BY trigger_name;

PROMPT ====================================
PROMPT 6. VERIFY INVALID OBJECTS
PROMPT ====================================

SELECT object_name, object_type, status
FROM user_objects
WHERE status = 'INVALID'
ORDER BY object_type, object_name;

PROMPT ====================================
PROMPT 7. VERIFY PACKAGES
PROMPT ====================================

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
AND object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG')
ORDER BY object_name, object_type;

PROMPT ====================================
PROMPT TRIGGER MANAGEMENT COMPLETED
PROMPT ====================================
