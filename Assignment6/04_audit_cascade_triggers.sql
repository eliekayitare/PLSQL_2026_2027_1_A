
-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, new_status, new_score, new_grade
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id, :NEW.student_id, :NEW.course_id,
            'I', :NEW.status, :NEW.score, :NEW.grade
        );

    ELSIF UPDATING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, old_status, new_status,
            old_score, new_score, old_grade, new_grade
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id, :NEW.student_id, :NEW.course_id,
            'U', :OLD.status, :NEW.status,
            :OLD.score, :NEW.score, :OLD.grade, :NEW.grade
        );

    ELSIF DELETING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, old_status, old_score, old_grade
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :OLD.enrollment_id, :OLD.student_id, :OLD.course_id,
            'D', :OLD.status, :OLD.score, :OLD.grade
        );
    END IF;
END;
/



-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW
-- Events  : UPDATE OF STATUS
-- Rules   : R8
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
BEGIN
    IF :OLD.status = 'Active'
       AND :NEW.status <> 'Active'
    THEN
        UPDATE enrollments
        SET status = 'Dropped'
        WHERE student_id = :NEW.student_id
          AND status = 'Active';
    END IF;
END;
/



-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R4
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OR DELETE ON enrollments
DECLARE
    v_violations NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_violations
    FROM (
        SELECT e.course_id
        FROM enrollments e
        JOIN courses c ON c.course_id = e.course_id
        WHERE e.status = 'Active'
        GROUP BY e.course_id, c.max_students
        HAVING COUNT(*) > c.max_students
    );

    IF v_violations > 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full
        );
    END IF;
END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode
        );
    END IF;
END;
/
