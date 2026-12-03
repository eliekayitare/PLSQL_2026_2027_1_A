-- =====================================================================
-- INSY 8311 - Assignment 6 : Guarding the Registrar Data (Triggers)
-- Script  : 04_audit_cascade_triggers.sql   (Phase 3)
-- Author  : Umubyeyi Alida | ID: 26459
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
-- Writes to ENROLLMENT_AUDIT only (not to ENROLLMENTS) -> no mutating table.
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
   v_action enrollment_audit.action%TYPE;
BEGIN
   IF INSERTING THEN
      v_action := 'I';
   ELSIF UPDATING THEN
      v_action := 'U';
   ELSE
      v_action := 'D';
   END IF;

   -- INSERT: :OLD values are NULL;  DELETE: :NEW values are NULL
   INSERT INTO enrollment_audit
          (audit_id, enrollment_id, student_id, course_id, action,
           old_status, new_status, old_score, new_score, old_grade, new_grade,
           changed_by, changed_at)
   VALUES (enrollment_audit_seq.NEXTVAL,
           NVL(:NEW.enrollment_id, :OLD.enrollment_id),
           NVL(:NEW.student_id,    :OLD.student_id),
           NVL(:NEW.course_id,     :OLD.course_id),
           v_action,
           :OLD.status, :NEW.status,
           :OLD.score,  :NEW.score,
           :OLD.grade,  :NEW.grade,
           USER, SYSTIMESTAMP);
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
-- The WHEN clause is plain SQL: it cannot reference package constants,
-- so 'Active' has to be written there. The body uses the constants.
-- The UPDATE below fires the ENROLLMENTS triggers (audit, capacity).
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NVL(NEW.status, '?') != 'Active')
BEGIN
   UPDATE enrollments
   SET    status     = trg_support_pkg.c_status_dropped
   WHERE  student_id = :NEW.student_id
   AND    status     = reg_constants_pkg.c_enrollment_active;

   DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now ' || :NEW.status
                        || ': ' || SQL%ROWCOUNT || ' Active enrollment(s) set to '
                        || trg_support_pkg.c_status_dropped);
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
-- Runs once, after the whole statement, when ENROLLMENTS is no longer
-- "mutating", so it may query it. If any course is over capacity the
-- error undoes the entire statement.
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
   CURSOR c_over IS
      SELECT c.course_code, c.max_students, COUNT(*) AS active_count
      FROM   enrollments e
             JOIN courses c ON c.course_id = e.course_id
      WHERE  e.status = reg_constants_pkg.c_enrollment_active
      GROUP  BY c.course_id, c.course_code, c.max_students
      HAVING COUNT(*) > c.max_students
      ORDER  BY c.course_code;

   r_over c_over%ROWTYPE;
BEGIN
   OPEN c_over;
   FETCH c_over INTO r_over;

   IF c_over%FOUND THEN
      CLOSE c_over;
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
         r_over.course_code || ' has ' || r_over.active_count
         || ' Active enrollments for ' || r_over.max_students || ' seats');
   END IF;

   CLOSE c_over;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
-- Why statement level: maintenance mode is about the STATEMENT, not about
-- any particular row. The flag is checked once per statement, before any
-- row is touched, so nothing has to be undone. It also blocks a statement
-- that would affect zero rows, and a 1,000-row UPDATE is checked once
-- instead of 1,000 times. The trigger needs no :NEW/:OLD values.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
   IF trg_support_pkg.is_maintenance_mode THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
         CASE
            WHEN INSERTING THEN 'INSERT'
            WHEN UPDATING  THEN 'UPDATE'
            ELSE                'DELETE'
         END || ' on ENROLLMENTS rejected');
   END IF;
END trg_enrollments_maintenance;
/

-- Compilation check: all triggers of the project
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

SELECT object_name, status
FROM   user_objects
WHERE  object_type = 'TRIGGER'
ORDER  BY object_name;

-- ---------------------------------------------------------------------
-- README question 1 - EXPERIMENT (run by hand, then undo)
-- ---------------------------------------------------------------------
-- 1. Temporarily add a capacity check to trg_enrollments_before_insert:
--    put these lines just before "END trg_enrollments_before_insert;"
--    in 03_validation_triggers.sql and run that trigger again:
--
--       DECLARE
--          v_active NUMBER;
--       BEGIN
--          SELECT COUNT(*) INTO v_active
--          FROM   enrollments                       -- <-- its own table!
--          WHERE  course_id = :NEW.course_id
--          AND    status    = reg_constants_pkg.c_enrollment_active;
--       END;
--
-- 2. Test it with an INSERT ... SELECT:
--
--       INSERT INTO enrollments (enrollment_id, student_id, course_id)
--       SELECT enrollment_seq.NEXTVAL, 1010, 103 FROM dual;
--
--    Expected: ORA-04091: table LECTURER.ENROLLMENTS is mutating,
--              trigger/function may not see it  (take the screenshot)
--
-- 3. ROLLBACK; then run 03_validation_triggers.sql again to restore the
--    original trigger.
-- ---------------------------------------------------------------------
