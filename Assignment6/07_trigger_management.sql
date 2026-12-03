-- ============================================================
-- Phase 5.2: Trigger Management
-- Purpose:
-- 1. List all triggers and their status.
-- 2. Test audit trigger while disabled.
-- 3. Roll back test changes and re-enable audit trigger.
-- 4. Verify trigger/package validity and rerun Phase 0 checks. 
-- Author  : Gisele Dushimimana | ID: 26710
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

PROMPT
PROMPT ============================================================
PROMPT 1. LIST ALL USER TRIGGERS
PROMPT ============================================================

COLUMN TRIGGER_NAME FORMAT A35
COLUMN TABLE_NAME FORMAT A25
COLUMN TRIGGER_TYPE FORMAT A25
COLUMN TRIGGERING_EVENT FORMAT A35
COLUMN STATUS FORMAT A10

SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    TRIGGER_TYPE,
    TRIGGERING_EVENT,
    STATUS
FROM USER_TRIGGERS
ORDER BY TABLE_NAME, TRIGGER_NAME;


PROMPT
PROMPT ============================================================
PROMPT 2. DISABLE AUDIT TRIGGER AND TEST IT
PROMPT ============================================================

PROMPT Disabling TRG_ENROLLMENTS_AUDIT...

ALTER TRIGGER trg_enrollments_audit DISABLE;

PROMPT Checking audit trigger status...

SELECT TRIGGER_NAME, STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME = 'TRG_ENROLLMENTS_AUDIT';


PROMPT
PROMPT Updating enrollment 1 while the audit trigger is disabled...

DECLARE
    v_audit_before NUMBER;
    v_audit_after  NUMBER;
    v_rows_updated NUMBER;
BEGIN
    -- Count audit records before the update.
    SELECT COUNT(*)
    INTO v_audit_before
    FROM enrollment_audit;

    -- Perform the test update.
    UPDATE enrollments
    SET score = score
    WHERE enrollment_id = 1;

    v_rows_updated := SQL%ROWCOUNT;

    -- Count audit records after the update.
    SELECT COUNT(*)
    INTO v_audit_after
    FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('Rows updated: ' || v_rows_updated);
    DBMS_OUTPUT.PUT_LINE('Audit rows before update: ' || v_audit_before);
    DBMS_OUTPUT.PUT_LINE('Audit rows after update:  ' || v_audit_after);

    IF v_rows_updated = 1 AND v_audit_before = v_audit_after THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS: No audit record was written because the audit trigger was disabled.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'CHECK RESULT: The update or audit count differed from expectations.'
        );
    END IF;
END;
/

PROMPT
PROMPT SQL CHECK: Audit rows for enrollment 1

SELECT
    audit_id,
    enrollment_id,
    action,
    changed_by,
    changed_at
FROM enrollment_audit
WHERE enrollment_id = 1
ORDER BY audit_id;


PROMPT
PROMPT ============================================================
PROMPT 3. ROLLBACK TEST UPDATE
PROMPT ============================================================

ROLLBACK;

PROMPT Test update rolled back.


PROMPT
PROMPT --===========================================================
PROMPT 4. ENABLE AUDIT TRIGGER AGAIN
PROMPT --===========================================================

ALTER TRIGGER trg_enrollments_audit ENABLE;

PROMPT Checking audit trigger is enabled again...

SELECT TRIGGER_NAME, STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME = 'TRG_ENROLLMENTS_AUDIT';


PROMPT
PROMPT -- ============================================================
PROMPT 5. VERIFY ALL TRIGGERS ARE VALID AND ENABLED
PROMPT --===========================================================

PROMPT Trigger status from USER_TRIGGERS:

SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    STATUS
FROM USER_TRIGGERS
ORDER BY TRIGGER_NAME;

PROMPT Trigger validity from USER_OBJECTS:

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE = 'TRIGGER'
ORDER BY OBJECT_NAME;


PROMPT
PROMPT --============================================================
PROMPT 6. VERIFY TRG_SUPPORT_PKG IS VALID
PROMPT --============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_SUPPORT_PKG'
ORDER BY OBJECT_TYPE;


PROMPT
PROMPT --===========================================================
PROMPT 7. PHASE 0 BASELINE QUERY 1: GRADE MISMATCHES
PROMPT --==========================================================

SELECT
    e.enrollment_id,
    s.first_name,
    s.last_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON s.student_id = e.student_id
JOIN courses c
    ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND e.grade <>
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END
ORDER BY e.enrollment_id;


PROMPT
PROMPT --============================================================
PROMPT 8. PHASE 0 BASELINE QUERY 2: COURSE CAPACITY VIOLATIONS
PROMPT --===========================================================

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;


PROMPT
PROMPT --===========================================================
PROMPT 9. PHASE 0 BASELINE QUERY 3: STUDENT FORMATTING VIOLATIONS
PROMPT --==========================================================

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR email <> LOWER(TRIM(email))
ORDER BY student_id;


PROMPT
PROMPT --============================================================
PROMPT 10. FINAL VERIFICATION
PROMPT --============================================================

PROMPT All Assignment 6 trigger management checks completed.

SELECT
    COUNT(*) AS total_triggers,
    SUM(CASE WHEN STATUS = 'ENABLED' THEN 1 ELSE 0 END)
        AS enabled_triggers,
    SUM(CASE WHEN STATUS = 'DISABLED' THEN 1 ELSE 0 END)
        AS disabled_triggers
FROM USER_TRIGGERS;

PROMPT End of 07_trigger_management.sql