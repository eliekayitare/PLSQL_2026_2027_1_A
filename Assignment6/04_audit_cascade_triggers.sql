-- ===========================================
-- FILE    : 04_audit_cascade_triggers.sql
-- Phase 3 : Audit, Cascade and Statement-Level
--           Triggers
-- Student : Melissa | ID: 28478
-- ===========================================

SET SERVEROUTPUT ON


-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10 (audit trail)
-- Author  : Melissa | ID: 28478
-- ===========================================
-- Writes one row to ENROLLMENT_AUDIT for every
-- INSERT (action='I'), UPDATE (action='U') or
-- DELETE (action='D').
-- INSERT: old values are NULL
-- DELETE: new values are NULL

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action CHAR(1);
BEGIN
    IF    INSERTING THEN v_action := 'I';
    ELSIF UPDATING  THEN v_action := 'U';
    ELSE                 v_action := 'D';
    END IF;

    INSERT INTO enrollment_audit (
        audit_id,
        enrollment_id,
        student_id,
        course_id,
        action,
        old_status, new_status,
        old_score,  new_score,
        old_grade,  new_grade,
        changed_by, changed_at
    ) VALUES (
        enrollment_audit_seq.NEXTVAL,
        NVL(:NEW.enrollment_id, :OLD.enrollment_id),
        NVL(:NEW.student_id,    :OLD.student_id),
        NVL(:NEW.course_id,     :OLD.course_id),
        v_action,
        :OLD.status,  :NEW.status,
        :OLD.score,   :NEW.score,
        :OLD.grade,   :NEW.grade,
        USER,         SYSTIMESTAMP
    );
END;
/


-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW
-- Events  : UPDATE OF status
-- WHEN    : old status was 'Active' and new
--           status is different
-- Rules   : R7 (cascade drop active enrolments)
-- Author  : Melissa | ID: 28478
-- ===========================================
-- When a student moves FROM Active to any other
-- status, sets their Active enrollments to
-- 'Dropped' and reports how many were changed.
-- The UPDATE on enrollments fires the audit
-- trigger automatically.

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
       SET status = 'Dropped'
     WHERE student_id = :NEW.student_id
       AND status     = 'Active';

    IF SQL%ROWCOUNT > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            SQL%ROWCOUNT || ' enrollment(s) set to Dropped'
            || ' for student ' || :NEW.student_id);
    END IF;
END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE
-- Rules   : R3 (capacity cannot be exceeded)
-- Author  : Melissa | ID: 28478
-- ===========================================
-- Statement-level trigger runs AFTER the entire
-- INSERT/UPDATE statement has finished. It runs
-- one GROUP BY query to find any course with
-- more Active enrollments than max_students.
-- If found, raises an error so the whole
-- statement is undone.
--
-- README QUESTION 1:
-- A row-level BEFORE trigger cannot do this
-- capacity check reliably because an
-- INSERT ... SELECT statement inserts multiple
-- rows. Each row-level firing sees only the
-- row being inserted, not the effect of the
-- other rows in the same statement. So the
-- first row might pass (1 seat left) and the
-- second row would also pass (still looks like
-- 1 seat left in the same statement), resulting
-- in overcrowding. The statement-level AFTER
-- trigger sees the full result after all rows
-- are inserted and can detect the violation
-- correctly with one GROUP BY query.

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
    v_active      NUMBER;
    v_max         NUMBER;
BEGIN
    BEGIN
        SELECT course_code, active_count, max_students
          INTO v_course_code, v_active, v_max
          FROM (
              SELECT c.course_code,
                     COUNT(e.enrollment_id) AS active_count,
                     c.max_students
                FROM enrollments e
                JOIN courses c ON c.course_id = e.course_id
               WHERE e.status = reg_constants_pkg.c_status_active
               GROUP BY c.course_code, c.max_students
              HAVING COUNT(e.enrollment_id) > c.max_students
          )
         WHERE ROWNUM = 1;

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            v_course_code || ' has ' || v_active
            || ' of ' || v_max || ' seats taken');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN NULL;
    END;
END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10 (maintenance mode)
-- Author  : Melissa | ID: 28478
-- ===========================================
-- Checks trg_support_pkg.is_maintenance_mode
-- before any DML on ENROLLMENTS and rejects
-- the whole statement if maintenance is on.
--
-- A STATEMENT-level trigger is the right level
-- here because maintenance mode is a session-
-- wide lock on the table. We want to block the
-- entire DML operation, not just individual
-- rows. A row-level trigger would fire once per
-- row and could not cleanly block a multi-row
-- INSERT without redundant checks. A single
-- statement-level trigger fires once regardless
-- of how many rows are affected.

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'All changes to ENROLLMENTS are blocked');
    END IF;
END;
/


-- ===========================================
-- Confirm all 4 triggers compiled
-- ===========================================
PROMPT === Phase 3 Triggers ===
SELECT trigger_name, trigger_type, triggering_event,
       table_name, status
  FROM user_triggers
 WHERE trigger_name IN (
       'TRG_ENROLLMENTS_AUDIT',
       'TRG_STUDENTS_STATUS_CASCADE',
       'TRG_ENROLLMENTS_CAPACITY',
       'TRG_ENROLLMENTS_MAINTENANCE')
 ORDER BY trigger_name;


-- ===========================================
-- Quick tests
-- ===========================================

-- Test audit trigger: update a score and check audit row
PROMPT === Test: audit trigger fires on score update ===
BEGIN
    UPDATE enrollments SET score = 85 WHERE enrollment_id = 76;
    ROLLBACK;
END;
/
SELECT audit_id, enrollment_id, action,
       old_score, new_score, old_grade, new_grade,
       TO_CHAR(changed_at,'HH24:MI:SS') AS changed_at
  FROM enrollment_audit
 WHERE enrollment_id = 76
 ORDER BY audit_id DESC
 FETCH FIRST 3 ROWS ONLY;

-- Test cascade: suspend student 1001, check enrollments dropped
PROMPT === Test: status cascade drops active enrollments ===
BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1001;
    DBMS_OUTPUT.PUT_LINE('Active enrollments remaining: ');
    FOR r IN (SELECT COUNT(*) AS cnt FROM enrollments
               WHERE student_id = 1001 AND status = 'Active') LOOP
        DBMS_OUTPUT.PUT_LINE(r.cnt);
    END LOOP;
    ROLLBACK;
END;
/

-- Test maintenance mode: block INSERT
PROMPT === Test: maintenance mode blocks DML ===
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    BEGIN
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id,
             enrollment_date, status)
        VALUES
            (enrollment_seq.NEXTVAL, 1010, 103, SYSDATE, 'Active');
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been blocked');
        ROLLBACK;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);
END;
/
