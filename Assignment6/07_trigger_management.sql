-- =====================================================================
-- FILE    : 07_trigger_management.sql            (Phase 5.2)
-- Purpose : DBA script - list the triggers, show what DISABLE does,
--           check that everything is VALID and ENABLED, and run the
--           Phase 0 baseline queries again.
-- Note    : ALTER TRIGGER is DDL: it COMMITS the open transaction before
--           and after it runs. That is why this script is separate from
--           06_go_live_test.sql (see README question 2).
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 1. All triggers with table, type, event and status
-- ---------------------------------------------------------------------
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

-- ---------------------------------------------------------------------
-- 2. Disable the audit trigger, change a row, prove nothing was audited
-- ---------------------------------------------------------------------
VARIABLE v_audit_before NUMBER
BEGIN
    SELECT COUNT(*) INTO :v_audit_before FROM enrollment_audit;
END;
/

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT :v_audit_before                                   AS audit_rows_before,
       (SELECT COUNT(*) FROM enrollment_audit)           AS audit_rows_after,
       (SELECT COUNT(*) FROM enrollment_audit
        WHERE  enrollment_id = 1
        AND    changed_at >= SYSTIMESTAMP - INTERVAL '5' MINUTE) AS new_rows_for_enrollment_1,
       CASE WHEN (SELECT COUNT(*) FROM enrollment_audit) = :v_audit_before
            THEN 'No audit row written (trigger disabled)'
            ELSE 'CHECK' END                             AS result
FROM   dual;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- ---------------------------------------------------------------------
-- 3. Every trigger ENABLED and VALID, and the packages VALID
-- ---------------------------------------------------------------------
SELECT t.trigger_name, t.table_name, t.status AS enabled_status, o.status AS valid_status
FROM   user_triggers t
       JOIN user_objects o
         ON o.object_name = t.trigger_name
        AND o.object_type = 'TRIGGER'
ORDER  BY t.table_name, t.trigger_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('TRG_SUPPORT_PKG', 'REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                       'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY object_name, object_type;

-- ---------------------------------------------------------------------
-- 4. Phase 0 baseline queries again
-- (The Go-Live test was rolled back, so any old data problems found in
--  Phase 0 are still stored in the tables: the triggers fix a row only
--  when it is inserted or updated. Section 5 below shows how the DBA
--  can repair them for good.)
-- ---------------------------------------------------------------------
-- (a) grade mismatches
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name           AS student_name,
       c.course_code,
       e.score,
       e.grade                                      AS stored_grade,
       CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE 'F'
       END                                          AS correct_grade
FROM   enrollments e
       JOIN students s ON s.student_id = e.student_id
       JOIN courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '-') <> CASE
                                WHEN e.score >= 90 THEN 'A'
                                WHEN e.score >= 80 THEN 'B'
                                WHEN e.score >= 70 THEN 'C'
                                WHEN e.score >= 60 THEN 'D'
                                ELSE 'F'
                            END
ORDER  BY e.enrollment_id;

-- (b) capacity check
SELECT c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c
       JOIN enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER  BY c.course_code;

-- (c) formatting check
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(TRIM(first_name))
   OR  last_name  <> INITCAP(TRIM(last_name))
ORDER  BY student_id;

-- ---------------------------------------------------------------------
-- 5. OPTIONAL one-time data repair (run only if the Registrar approves).
--    "Touching" the rows lets the triggers clean them; COMMIT makes it
--    permanent. Remove the comment marks to run it, then run section 4
--    again: all three queries should then return no rows.
-- ---------------------------------------------------------------------
-- UPDATE enrollments SET score = score WHERE score IS NOT NULL;
-- UPDATE students
-- SET    first_name = first_name, last_name = last_name, email = email
-- WHERE  email      <> LOWER(email)
--    OR  first_name <> INITCAP(TRIM(first_name))
--    OR  last_name  <> INITCAP(TRIM(last_name));
-- COMMIT;
