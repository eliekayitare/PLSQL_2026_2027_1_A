
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- AUDIT, CASCADE AND STATEMENT-LEVEL TRIGGERS
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- Group: A
-- Schema: DESIREE
-- File: 04_audit_cascade_triggers.sql
-- ============================================================


-- ============================================================
-- TRIGGER: TRG_ENROLLMENTS_AUDIT
-- Table: ENROLLMENTS
-- Timing: AFTER
-- Level: ROW
-- Events: INSERT OR UPDATE OR DELETE
-- Rules: R7
-- Purpose: Record old and new enrollment values for auditing.
-- Author: Desiree Monconjay Jacobs
-- Student ID: 25902
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO enrollment_audit (
            audit_id,
            enrollment_id,
            student_id,
            course_id,
            action,
            old_status,
            new_status,
            old_score,
            new_score,
            old_grade,
            new_grade,
            changed_by,
            changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id,
            :NEW.student_id,
            :NEW.course_id,
            'I',
            NULL,
            :NEW.status,
            NULL,
            :NEW.score,
            NULL,
            :NEW.grade,
            USER,
            SYSTIMESTAMP
        );

    ELSIF UPDATING THEN
        INSERT INTO enrollment_audit (
            audit_id,
            enrollment_id,
            student_id,
            course_id,
            action,
            old_status,
            new_status,
            old_score,
            new_score,
            old_grade,
            new_grade,
            changed_by,
            changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id,
            :NEW.student_id,
            :NEW.course_id,
            'U',
            :OLD.status,
            :NEW.status,
            :OLD.score,
            :NEW.score,
            :OLD.grade,
            :NEW.grade,
            USER,
            SYSTIMESTAMP
        );

    ELSIF DELETING THEN
        INSERT INTO enrollment_audit (
            audit_id,
            enrollment_id,
            student_id,
            course_id,
            action,
            old_status,
            new_status,
            old_score,
            new_score,
            old_grade,
            new_grade,
            changed_by,
            changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :OLD.enrollment_id,
            :OLD.student_id,
            :OLD.course_id,
            'D',
            :OLD.status,
            NULL,
            :OLD.score,
            NULL,
            :OLD.grade,
            NULL,
            USER,
            SYSTIMESTAMP
        );
    END IF;
END;
/


-- ============================================================
-- TRIGGER: TRG_STUDENTS_STATUS_CASCADE
-- Table: STUDENTS
-- Timing: AFTER
-- Level: ROW
-- Events: UPDATE OF STATUS
-- Rules: R8
-- Purpose: Drop active enrollments when a student stops
--          being Active.
-- Author: Desiree Monconjay Jacobs
-- Student ID: 25902
-- ============================================================

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments dropped: ' || SQL%ROWCOUNT
    );
END;
/


-- ============================================================
-- TRIGGER: TRG_ENROLLMENTS_CAPACITY
-- Table: ENROLLMENTS
-- Timing: AFTER
-- Level: STATEMENT
-- Events: INSERT OR UPDATE OF STATUS
-- Rules: R4
-- Purpose: Prevent active enrollments from exceeding course
--          maximum capacity.
-- Author: Desiree Monconjay Jacobs
-- Student ID: 25902
-- ============================================================

-- IMPORTANT DESIGN NOTE:
-- This trigger is statement-level so it can inspect the final
-- enrollment state after the DML statement completes.
-- A row-level trigger querying ENROLLMENTS would cause
-- ORA-04091 (mutating-table error).

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
BEGIN
    -- Identify any course whose active enrollment exceeds
    -- its maximum allowed capacity.
    SELECT MIN(course_code)
    INTO v_course_code
    FROM (
        SELECT c.course_code
        FROM courses c
        JOIN enrollments e
          ON e.course_id = c.course_id
        WHERE UPPER(e.status) = 'ACTIVE'
        GROUP BY c.course_id, c.course_code, c.max_students
        HAVING COUNT(*) > c.max_students
    );

    IF v_course_code IS NOT NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Course capacity exceeded for course ' || v_course_code
        );
    END IF;
END;
/


-- ============================================================
-- TRIGGER: TRG_ENROLLMENTS_MAINTENANCE
-- Table: ENROLLMENTS
-- Timing: BEFORE
-- Level: STATEMENT
-- Events: INSERT OR UPDATE OR DELETE
-- Rules: R10
-- Purpose: Block all enrollment changes while maintenance
--          mode is enabled.
-- Author: Desiree Monconjay Jacobs
-- Student ID: 25902
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    -- Statement-level timing checks maintenance mode once
    -- before the DML statement affects any enrollment rows.
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are disabled during maintenance mode.'
        );
    END IF;
END;
/


-- ============================================================
-- END OF PHASE 3 TRIGGERS
-- ============================================================
