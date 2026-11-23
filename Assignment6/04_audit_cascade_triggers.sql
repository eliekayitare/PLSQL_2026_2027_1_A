-- ============================================================
-- 04_audit_cascade_triggers.sql  -- Phase 3
-- Assignment 6: Guarding the Registrar Data - Triggers
-- Run as LECTURER in XEPDB1, after scripts 01, 02 and 03.
-- Requires: ENROLLMENT_AUDIT, ENROLLMENT_AUDIT_SEQ (Phase 0),
--           trg_support_pkg (Phase 1).
-- ============================================================
SET SERVEROUTPUT ON
SET DEFINE OFF

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : Record every INSERT, UPDATE and DELETE on ENROLLMENTS in ENROLLMENT_AUDIT (old/new values, user, time)
-- Table   : ENROLLMENTS
-- Timing  : AFTER  | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Muhirwa Evase | ID: 27957
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action CHAR(1);
BEGIN
  IF INSERTING THEN
    v_action := 'I';
  ELSIF UPDATING THEN
    v_action := 'U';
  ELSE
    v_action := 'D';
  END IF;

  -- On INSERT the :OLD values are NULL, on DELETE the :NEW values are NULL,
  -- so the same statement works for all three events.
  INSERT INTO enrollment_audit
    (audit_id, enrollment_id, student_id, course_id, action,
     old_status, new_status, old_score, new_score, old_grade, new_grade)
  VALUES
    (enrollment_audit_seq.NEXTVAL,
     COALESCE(:NEW.enrollment_id, :OLD.enrollment_id),
     COALESCE(:NEW.student_id,    :OLD.student_id),
     COALESCE(:NEW.course_id,     :OLD.course_id),
     v_action,
     :OLD.status, :NEW.status,
     :OLD.score,  :NEW.score,
     :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : When a student stops being Active, set all his/her Active enrollments to Dropped
-- Table   : STUDENTS
-- Timing  : AFTER  | Level: ROW (with WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Muhirwa Evase | ID: 27957
-- ===========================================
-- The WHEN clause means the body only runs when a student changes from
-- 'Active' to any other status. The UPDATE below fires the ENROLLMENTS
-- triggers (audit row trigger, capacity and maintenance statement
-- triggers), which is intended. It does not fire trg_enrollments_score,
-- because that trigger only listens to UPDATE OF score, grade.
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
DECLARE
  v_dropped PLS_INTEGER;
BEGIN
  UPDATE enrollments
     SET status = 'Dropped'
   WHERE student_id = :NEW.student_id
     AND status     = 'Active';

  v_dropped := SQL%ROWCOUNT;

  DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now '
                       || :NEW.status || ': ' || v_dropped
                       || ' Active enrollment(s) set to Dropped');
END trg_students_status_cascade;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : After the statement, reject it if any course has more Active enrollments than max_students
-- Table   : ENROLLMENTS
-- Timing  : AFTER  | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Muhirwa Evase | ID: 27957
-- ===========================================
-- Statement level because counting Active enrollments needs to read
-- ENROLLMENTS. A row-level trigger would raise ORA-04091 (mutating
-- table); after the whole statement has finished the table is stable and
-- can be queried. Raising the error undoes the whole statement.
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
BEGIN
  -- One query finds every course that is over capacity.
  FOR r IN (SELECT c.course_code,
                   c.max_students,
                   COUNT(*) AS active_count
              FROM enrollments e
              JOIN courses c ON c.course_id = e.course_id
             WHERE e.status = 'Active'
             GROUP BY c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students
             ORDER BY c.course_code)
  LOOP
    trg_support_pkg.raise_error(
      trg_support_pkg.c_err_course_full,
      r.course_code || ' has ' || r.active_count || ' of '
                    || r.max_students || ' seats taken');
  END LOOP;
END trg_enrollments_capacity;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : Block all changes to ENROLLMENTS while maintenance mode is switched on
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Muhirwa Evase | ID: 27957
-- ===========================================
-- Why statement level: maintenance mode is a property of the whole
-- operation, not of any row. The check needs to run once, before any row
-- is touched, and it must also block a DELETE or UPDATE that matches zero
-- rows. A row-level trigger would run once per row (wasted work) and would
-- never fire at all when no row qualifies.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(
      trg_support_pkg.c_err_maintenance_mode,
      'ENROLLMENTS cannot be changed while maintenance mode is on');
  END IF;
END trg_enrollments_maintenance;
/
SHOW ERRORS

-- ------------------------------------------------------------
-- Quick compile check: all four triggers must be VALID / ENABLED
-- ------------------------------------------------------------
SELECT t.trigger_name, t.table_name, t.trigger_type,
       t.triggering_event, t.status, o.status AS object_status
  FROM user_triggers t
  JOIN user_objects  o ON o.object_name = t.trigger_name
                      AND o.object_type = 'TRIGGER'
 WHERE t.trigger_name IN ('TRG_ENROLLMENTS_AUDIT',
                          'TRG_STUDENTS_STATUS_CASCADE',
                          'TRG_ENROLLMENTS_CAPACITY',
                          'TRG_ENROLLMENTS_MAINTENANCE')
 ORDER BY t.trigger_name;


-- ============================================================
-- 04_audit_cascade_triggers.sql  -- Phase 3
-- Assignment 6: Guarding the Registrar Data - Triggers
-- Run as LECTURER in XEPDB1, after scripts 01, 02 and 03.
-- Requires: ENROLLMENT_AUDIT, ENROLLMENT_AUDIT_SEQ (Phase 0),
--           trg_support_pkg (Phase 1).
-- ============================================================
SET SERVEROUTPUT ON
SET DEFINE OFF

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : Record every INSERT, UPDATE and DELETE on ENROLLMENTS in ENROLLMENT_AUDIT (old/new values, user, time)
-- Table   : ENROLLMENTS
-- Timing  : AFTER  | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Muhirwa Evase | ID: 27957
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action CHAR(1);
BEGIN
  IF INSERTING THEN
    v_action := 'I';
  ELSIF UPDATING THEN
    v_action := 'U';
  ELSE
    v_action := 'D';
  END IF;

  -- On INSERT the :OLD values are NULL, on DELETE the :NEW values are NULL,
  -- so the same statement works for all three events.
  INSERT INTO enrollment_audit
    (audit_id, enrollment_id, student_id, course_id, action,
     old_status, new_status, old_score, new_score, old_grade, new_grade)
  VALUES
    (enrollment_audit_seq.NEXTVAL,
     COALESCE(:NEW.enrollment_id, :OLD.enrollment_id),
     COALESCE(:NEW.student_id,    :OLD.student_id),
     COALESCE(:NEW.course_id,     :OLD.course_id),
     v_action,
     :OLD.status, :NEW.status,
     :OLD.score,  :NEW.score,
     :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : When a student stops being Active, set all his/her Active enrollments to Dropped
-- Table   : STUDENTS
-- Timing  : AFTER  | Level: ROW (with WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Muhirwa Evase | ID: 27957
-- ===========================================
-- The WHEN clause means the body only runs when a student changes from
-- 'Active' to any other status. The UPDATE below fires the ENROLLMENTS
-- triggers (audit row trigger, capacity and maintenance statement
-- triggers), which is intended. It does not fire trg_enrollments_score,
-- because that trigger only listens to UPDATE OF score, grade.
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
DECLARE
  v_dropped PLS_INTEGER;
BEGIN
  UPDATE enrollments
     SET status = 'Dropped'
   WHERE student_id = :NEW.student_id
     AND status     = 'Active';

  v_dropped := SQL%ROWCOUNT;

  DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now '
                       || :NEW.status || ': ' || v_dropped
                       || ' Active enrollment(s) set to Dropped');
END trg_students_status_cascade;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : After the statement, reject it if any course has more Active enrollments than max_students
-- Table   : ENROLLMENTS
-- Timing  : AFTER  | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Muhirwa Evase | ID: 27957
-- ===========================================
-- Statement level because counting Active enrollments needs to read
-- ENROLLMENTS. A row-level trigger would raise ORA-04091 (mutating
-- table); after the whole statement has finished the table is stable and
-- can be queried. Raising the error undoes the whole statement.
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
BEGIN
  -- One query finds every course that is over capacity.
  FOR r IN (SELECT c.course_code,
                   c.max_students,
                   COUNT(*) AS active_count
              FROM enrollments e
              JOIN courses c ON c.course_id = e.course_id
             WHERE e.status = 'Active'
             GROUP BY c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students
             ORDER BY c.course_code)
  LOOP
    trg_support_pkg.raise_error(
      trg_support_pkg.c_err_course_full,
      r.course_code || ' has ' || r.active_count || ' of '
                    || r.max_students || ' seats taken');
  END LOOP;
END trg_enrollments_capacity;
/
SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : Block all changes to ENROLLMENTS while maintenance mode is switched on
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Muhirwa Evase | ID: 27957
-- ===========================================
-- Why statement level: maintenance mode is a property of the whole
-- operation, not of any row. The check needs to run once, before any row
-- is touched, and it must also block a DELETE or UPDATE that matches zero
-- rows. A row-level trigger would run once per row (wasted work) and would
-- never fire at all when no row qualifies.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(
      trg_support_pkg.c_err_maintenance_mode,
      'ENROLLMENTS cannot be changed while maintenance mode is on');
  END IF;
END trg_enrollments_maintenance;
/
SHOW ERRORS

-- ------------------------------------------------------------
-- Quick compile check: all four triggers must be VALID / ENABLED
-- ------------------------------------------------------------
SELECT t.trigger_name, t.table_name, t.trigger_type,
       t.triggering_event, t.status, o.status AS object_status
  FROM user_triggers t
  JOIN user_objects  o ON o.object_name = t.trigger_name
                      AND o.object_type = 'TRIGGER'
 WHERE t.trigger_name IN ('TRG_ENROLLMENTS_AUDIT',
                          'TRG_STUDENTS_STATUS_CASCADE',
                          'TRG_ENROLLMENTS_CAPACITY',
                          'TRG_ENROLLMENTS_MAINTENANCE')
 ORDER BY t.trigger_name;
