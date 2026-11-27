-- ===========================================
-- FILE    : 07_trigger_management.sql
-- Phase 5 : Trigger Management Script
-- Student : Melissa | ID: 28478
-- ===========================================
-- README ANSWER 2:
-- ALTER TRIGGER is a DDL statement. In Oracle,
-- every DDL statement issues an implicit COMMIT
-- before it executes and another after. This
-- means any uncommitted DML in the session
-- (INSERT, UPDATE, DELETE) is permanently saved
-- the moment ALTER TRIGGER runs - there is no
-- way to roll it back afterwards.
-- This is why trigger management is kept in a
-- separate script from the Go-Live test: the
-- test must end with a clean ROLLBACK, but if
-- we ran ALTER TRIGGER inside the same session
-- before the ROLLBACK, the implicit COMMIT would
-- permanently save the test data we were trying
-- to roll back.
--
-- README ANSWER 3:
-- After the triggers are in place, these checks
-- inside registrar_pkg are redundant:
--   - The student-active check in can_enroll:
--     trg_enrollments_before_insert now rejects
--     inactive students at the INSERT level.
--   - The capacity check in can_enroll:
--     trg_enrollments_capacity blocks overcrowding
--     at the statement level.
--   - The score range check in record_score:
--     trg_enrollments_score now rejects out-of-
--     range scores and auto-rounds them.
-- However, it is better to KEEP these checks in
-- registrar_pkg. The procedure gives a clear,
-- user-friendly message BEFORE the INSERT/UPDATE
-- happens. The trigger only fires after the DML
-- begins, raising ORA-20xxx which is less clear
-- to end users. Defence in depth also means that
-- if a trigger is accidentally disabled, the
-- procedures still protect the data.
-- ===========================================

SET SERVEROUTPUT ON


-- ===========================================
-- 5.2(a) List all triggers with status
-- ===========================================
PROMPT === All Assignment 6 Triggers ===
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
       'TRG_ENROLLMENTS_MAINTENANCE')
 ORDER BY table_name, trigger_name;


-- ===========================================
-- 5.2(b) Disable trg_enrollments_audit,
--         run an UPDATE, verify no audit row,
--         rollback, re-enable
-- ===========================================
PROMPT === Disabling trg_enrollments_audit ===
ALTER TRIGGER trg_enrollments_audit DISABLE;

-- Run an update that would normally fire the audit
BEGIN
    UPDATE enrollments SET score = 80
     WHERE enrollment_id = 76;

    -- Check no audit row was written for this update
    DECLARE
        v_cnt NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_cnt
          FROM enrollment_audit
         WHERE enrollment_id = 76
           AND changed_at   >= SYSTIMESTAMP - INTERVAL '5' SECOND;

        IF v_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: audit trigger disabled, no row written');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || v_cnt || ' audit row(s) found');
        END IF;
    END;

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');
END;
/

PROMPT === Re-enabling trg_enrollments_audit ===
ALTER TRIGGER trg_enrollments_audit ENABLE;

PROMPT === Trigger status after re-enable ===
SELECT trigger_name, status
  FROM user_triggers
 WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


-- ===========================================
-- 5.2(c) Confirm all triggers and package VALID
-- ===========================================
PROMPT === All triggers and packages VALID ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE (object_type IN ('PACKAGE','PACKAGE BODY')
        AND object_name IN (
            'TRG_SUPPORT_PKG','REG_CONSTANTS_PKG',
            'REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG'))
    OR object_type = 'TRIGGER'
 ORDER BY object_type, object_name;

-- Any invalid objects
SELECT object_name, object_type
  FROM user_objects
 WHERE status = 'INVALID'
   AND object_type IN ('TRIGGER','PACKAGE','PACKAGE BODY')
 ORDER BY object_type;

SELECT 'All triggers and packages are VALID' AS result FROM dual
 WHERE NOT EXISTS (
     SELECT 1 FROM user_objects
      WHERE status = 'INVALID'
        AND object_type IN ('TRIGGER','PACKAGE','PACKAGE BODY'));


-- ===========================================
-- 5.2(d) Re-run Phase 0 baseline queries
--         to show triggers fixed the data
-- ===========================================
PROMPT === Phase 0 Baseline Query 1: Grade Mismatches (should be 0 after trigger) ===
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name       AS student_name,
    c.course_code,
    e.score,
    e.grade                                  AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE                    'F'
    END                                      AS correct_grade
FROM   enrollments e
JOIN   students    s ON s.student_id = e.student_id
JOIN   courses     c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
  AND  e.grade <>
       CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE                    'F'
       END
ORDER BY e.enrollment_id;

PROMPT === Phase 0 Baseline Query 2: Capacity Check ===
SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
JOIN   enrollments e
    ON e.course_id = c.course_id
   AND e.status    = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

PROMPT === Phase 0 Baseline Query 3: Formatting Check ===
SELECT
    student_id, first_name, last_name, email
FROM   students
WHERE  first_name <> INITCAP(first_name)
    OR last_name  <> INITCAP(last_name)
    OR email      <> LOWER(email)
ORDER BY student_id;
