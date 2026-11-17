-- =====================================================================
-- Assignment 6 - Script 07 : trigger management (Phase 5.2)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- A script for the database administrator. Kept separate from the
-- Go-Live test because ALTER TRIGGER is DDL and commits the session's
-- open transaction (see README question 2).
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 220
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 1. All triggers with their table, type, triggering event and status
-- ---------------------------------------------------------------------
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

-- ---------------------------------------------------------------------
-- 2. Disable the audit trigger, change a row, show no audit row was
--    written, roll back, enable the trigger again
-- ---------------------------------------------------------------------
VARIABLE g_audit_before NUMBER
EXEC SELECT COUNT(*) INTO :g_audit_before FROM enrollment_audit;

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';                     -- DISABLED

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT :g_audit_before                                        AS audit_rows_before,
       (SELECT COUNT(*) FROM enrollment_audit)                AS audit_rows_after,
       (SELECT COUNT(*) FROM enrollment_audit) - :g_audit_before AS new_audit_rows  -- 0
FROM   dual;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';                     -- ENABLED

-- ---------------------------------------------------------------------
-- 3. Every trigger and the package: VALID and ENABLED
-- ---------------------------------------------------------------------
SELECT t.trigger_name, t.table_name,
       t.status AS enabled,
       o.status AS compiled
FROM   user_triggers t
       JOIN user_objects o
         ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
ORDER  BY t.table_name, t.trigger_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('TRG_SUPPORT_PKG', 'REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                       'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY object_name, object_type;

-- ---------------------------------------------------------------------
-- 4. The three Phase 0 baseline queries again
-- ---------------------------------------------------------------------

-- (a) grade mismatches
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade                            AS stored_grade,
       x.correct_grade
FROM  (SELECT enrollment_id,
              CASE
                  WHEN score >= 90 THEN 'A'
                  WHEN score >= 80 THEN 'B'
                  WHEN score >= 70 THEN 'C'
                  WHEN score >= 60 THEN 'D'
                  ELSE 'F'
              END AS correct_grade
       FROM   enrollments
       WHERE  score IS NOT NULL) x
       JOIN enrollments e ON e.enrollment_id = x.enrollment_id
       JOIN students    s ON s.student_id    = e.student_id
       JOIN courses     c ON c.course_id     = e.course_id
WHERE  NVL(e.grade, '-') <> x.correct_grade
ORDER  BY e.enrollment_id;

-- (b) capacity check
SELECT c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
       JOIN enrollments e
         ON  e.course_id = c.course_id
         AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER  BY c.course_code;

-- (c) formatting check
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER  BY student_id;
