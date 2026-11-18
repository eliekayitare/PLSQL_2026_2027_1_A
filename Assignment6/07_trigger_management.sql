
-- ===========================================
-- PHASE 5.2: TRIGGER MANAGEMENT
-- Purpose : Inspect and manage database triggers
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

-- 5.2.1: List all triggers

SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;


-- 5.2.2: Disable audit trigger

ALTER TRIGGER trg_enrollments_audit DISABLE;


-- CHECK THE STATUS

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


-- 5.2.3: Update enrollment while audit trigger is disabled

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;


-- CHECK IF AUDIT RECORD SAVED
SELECT COUNT(*) AS audit_records
FROM enrollment_audit
WHERE enrollment_id = 1
AND action = 'U';

ROLLBACK;

-- 5.2.4: Enable audit trigger

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- CHECK STATUS AGAIN

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

--5.2.5 – Check all triggers

SELECT
    trigger_name,
    status
FROM user_triggers
ORDER BY trigger_name;

--5.2.6 – Check all packages
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;


SELECT trigger_name, status
FROM user_triggers
ORDER BY trigger_name;