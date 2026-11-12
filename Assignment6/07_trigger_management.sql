/* ============================================================================
   ASSIGNMENT 6 - GUARDING THE REGISTRAR DATA (TRIGGERS)
   Script  : 07_trigger_management.sql   (Phase 5.2 - trigger management)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   Audience: database administrator. Run AFTER the Go-Live test.
   Note    : ALTER TRIGGER is DDL and commits the open transaction, which is
             why this script is separate from 06_go_live_test.sql.
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN trigger_name      FORMAT A30
COLUMN table_name        FORMAT A12
COLUMN trigger_type      FORMAT A16
COLUMN triggering_event  FORMAT A26
COLUMN status            FORMAT A9
COLUMN object_name       FORMAT A30
COLUMN object_type       FORMAT A13
COLUMN student_name      FORMAT A20
COLUMN email             FORMAT A26
COLUMN first_name        FORMAT A12
COLUMN last_name         FORMAT A12
COLUMN stored_grade      FORMAT A12
COLUMN correct_grade     FORMAT A13

-- ----------------------------------------------------------------------------
-- 1. All triggers with their table, type, event and status
-- ----------------------------------------------------------------------------
PROMPT === 1. Triggers ===
SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

-- ----------------------------------------------------------------------------
-- 2. Disable the audit trigger, prove nothing is audited, enable it again
-- ----------------------------------------------------------------------------
PROMPT === 2. Disable trg_enrollments_audit ===
ALTER TRIGGER trg_enrollments_audit DISABLE;

VARIABLE v_audit_start NUMBER
BEGIN
  SELECT NVL(MAX(audit_id), 0) INTO :v_audit_start FROM enrollment_audit;
END;
/

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

-- expect 0: the update ran, but the disabled trigger wrote no audit row
SELECT COUNT(*) AS audit_rows_written
  FROM enrollment_audit
 WHERE audit_id > :v_audit_start;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status
  FROM user_triggers
 WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

-- ----------------------------------------------------------------------------
-- 3. Every trigger and the support package are VALID and ENABLED
-- ----------------------------------------------------------------------------
PROMPT === 3. Status of the triggers and trg_support_pkg ===
SELECT o.object_name, o.object_type, o.status,
       t.status AS enabled
  FROM user_objects o
  LEFT JOIN user_triggers t ON t.trigger_name = o.object_name
 WHERE o.object_type = 'TRIGGER'
    OR o.object_name = 'TRG_SUPPORT_PKG'
 ORDER BY o.object_type, o.object_name;

-- ----------------------------------------------------------------------------
-- 4. The three Phase 0 baseline queries, run again
-- ----------------------------------------------------------------------------
PROMPT === 4a. Grade mismatches ===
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
         ELSE                    'F'
       END                                          AS correct_grade
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses  c ON c.course_id  = e.course_id
 WHERE e.score IS NOT NULL
   AND NVL(e.grade, '-') != CASE
                              WHEN e.score >= 90 THEN 'A'
                              WHEN e.score >= 80 THEN 'B'
                              WHEN e.score >= 70 THEN 'C'
                              WHEN e.score >= 60 THEN 'D'
                              ELSE                    'F'
                            END
 ORDER BY e.enrollment_id;

PROMPT === 4b. Capacity check ===
SELECT c.course_code,
       c.max_students,
       COUNT(*)                                     AS active_enrollments
  FROM courses c
  JOIN enrollments e
    ON e.course_id = c.course_id
   AND e.status    = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
 ORDER BY c.course_code;

PROMPT === 4c. Formatting check ===
SELECT student_id, first_name, last_name, email
  FROM students
 WHERE email      != LOWER(email)
    OR first_name != INITCAP(first_name)
    OR last_name  != INITCAP(last_name)
 ORDER BY student_id;
