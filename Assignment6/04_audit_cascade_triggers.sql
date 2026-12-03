Phase 3: Audit, Cascade and Statement-Level Triggers 

3.1  trg_enrollments_audit.


-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7 
-- Author  : Gisele Dushimimana | ID: 26710
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW

DECLARE
    v_action CHAR(1);

BEGIN
    -- Identify the type of DML operation
    IF INSERTING THEN
        v_action := 'I';

    ELSIF UPDATING THEN
        v_action := 'U';

    ELSIF DELETING THEN
        v_action := 'D';
    END IF;

    -- Record the change in the audit table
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
        COALESCE(:NEW.enrollment_id, :OLD.enrollment_id),
        COALESCE(:NEW.student_id, :OLD.student_id),
        COALESCE(:NEW.course_id, :OLD.course_id),
        v_action,
        :OLD.status,
        :NEW.status,
        :OLD.score,
        :NEW.score,
        :OLD.grade,
        :NEW.grade,
        USER,
        SYSTIMESTAMP
    );
END;
/
--========================================================================================

## Test:

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

SELECT
    audit_id,
    enrollment_id,
    action,
    old_status,
    new_status,
    old_score,
    new_score,
    old_grade,
    new_grade,
    changed_by
FROM enrollment_audit
ORDER BY audit_id DESC;

ROLLBACK;

SELECT COUNT(*) AS total_audit_records
FROM enrollment_audit;

3.2 trg_students_status_cascade.


-- =========================================================
-- Trigger: trg_students_status_cascade
-- Purpose: Automatically drop active enrollments when a
--          student's status changes from Active to another
--          status.
-- Table: STUDENTS
-- Timing: AFTER
-- Level: ROW
-- Events: UPDATE OF STATUS
-- Rules: Student status cascade
-- - Author  : Gisele Dushimimana | ID: 26710
-- =========================================================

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
        'Student ID ' || :NEW.student_id ||
        ': ' || SQL%ROWCOUNT ||
        ' active enrollment(s) changed to Dropped.'
    );

END;
/

3.3 trg_enrollments_capacity. 


-- =========================================================
-- Trigger: trg_enrollments_capacity
-- Purpose: Prevent courses from exceeding maximum capacity
-- Table: ENROLLMENTS
-- Timing: AFTER
-- Level: STATEMENT
-- Events: INSERT OR UPDATE
-- Rules: R4 - Course capacity
-- Author  : Gisele Dushimimana | ID: 26710
-- =========================================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE ON enrollments
DECLARE
BEGIN
    FOR rec IN (
        SELECT c.course_id,
               c.course_name,
               c.max_students,
               COUNT(e.enrollment_id) AS active_count
        FROM courses c
        JOIN enrollments e
            ON c.course_id = e.course_id
        WHERE e.status = 'Active'
        GROUP BY c.course_id,
                 c.course_name,
                 c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    )
    LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Course ' || rec.course_name ||
            ' has ' || rec.active_count ||
            ' active enrollments, exceeding capacity of ' ||
            rec.max_students
        );
    END LOOP;
END;
/


3.4  trg_enrollments_maintenance. 



-- =========================================================
-- Trigger: trg_enrollments_maintenance
-- Purpose: Block enrollment modifications during maintenance
-- Table: ENROLLMENTS
-- Timing: BEFORE
-- Level: STATEMENT
-- Events: INSERT OR UPDATE OR DELETE
-- Rules: Maintenance mode protection
-- Author  : Gisele Dushimimana | ID: 26710

-- =========================================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN

    -- A statement-level trigger is appropriate because
    -- maintenance mode applies to the entire SQL statement,
    -- not to individual rows. It checks once before any
    -- enrollment rows are modified and avoids row-level
    -- mutating-table issues.

    IF trg_support_pkg.is_maintenance_mode THEN

        RAISE_APPLICATION_ERROR(
            -20108,
            'Enrollment changes are blocked during maintenance mode.'
        );

    END IF;

END;
/