-- =============================================================================
-- TRIGGER: trg_enrollments_audit
-- Table  : ENROLLMENTS
-- Timing : AFTER  Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R7
-- Author : Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade,
            changed_by, changed_at
        ) VALUES (
            enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, 'I',
            NULL, :NEW.status, NULL, :NEW.score, NULL, :NEW.grade,
            USER, SYSTIMESTAMP
        );
    ELSIF UPDATING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade,
            changed_by, changed_at
        ) VALUES (
            enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, 'U',
            :OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade,
            USER, SYSTIMESTAMP
        );
    ELSIF DELETING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade,
            changed_by, changed_at
        ) VALUES (
            enrollment_audit_seq.NEXTVAL, :OLD.enrollment_id, :OLD.student_id, :OLD.course_id, 'D',
            :OLD.status, NULL, :OLD.score, NULL, :OLD.grade, NULL,
            USER, SYSTIMESTAMP
        );
    END IF;
END;
/

-- =============================================================================
-- TRIGGER: trg_students_status_cascade
-- Table  : STUDENTS
-- Timing : AFTER  Level: ROW (WHEN clause)
-- Events : UPDATE OF status
-- Rules  : R8
-- Author : Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
       SET status = 'Dropped'
     WHERE student_id = :NEW.student_id
       AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) set to Dropped for student ' || :NEW.student_id);
END;
/

-- =============================================================================
-- TRIGGER: trg_enrollments_capacity
-- Table  : ENROLLMENTS
-- Timing : AFTER  Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules  : R4
-- Author : Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
    v_active      PLS_INTEGER;
    v_max         PLS_INTEGER;
BEGIN
    SELECT course_code, active_cnt, max_students
      INTO v_course_code, v_active, v_max
      FROM (
            SELECT c.course_code, COUNT(*) AS active_cnt, c.max_students
              FROM courses c
              JOIN enrollments e ON e.course_id = c.course_id
             WHERE e.status = 'Active'
             GROUP BY c.course_id, c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students
           )
     WHERE ROWNUM = 1;

    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_course_code || ' has ' || v_active || ' of ' || v_max || ' seats taken'
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;
END;
/

-- =============================================================================
-- TRIGGER: trg_enrollments_maintenance
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R10
-- Author : Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
-- Statement-level is the right level for R10 because maintenance mode is a
-- session-wide switch: checking it once before any row fires stops the DML
-- immediately (even for 0-row statements) without redundant per-row checks.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'ENROLLMENTS changes are temporarily disabled'
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_enrollments_audit
SHOW ERRORS TRIGGER trg_students_status_cascade
SHOW ERRORS TRIGGER trg_enrollments_capacity
SHOW ERRORS TRIGGER trg_enrollments_maintenance