-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table : Enrollments
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE or DELETE
-- Rules : R7
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN

    -- INSERT operation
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
            new_grade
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
            :NEW.grade
        );


    -- UPDATE operation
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
            new_grade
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
            :NEW.grade
        );


    -- DELETE operation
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
            new_grade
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
            NULL
        );

    END IF;

END;
/


-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table : Students
-- Timing : BEFORE | Level: ROW
-- Events : UPDATE OF status
-- Rules : R8
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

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


-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table : Enrollments
-- Timing : AFTER | Level: STATEMENT
-- Events : INSERT OR UPDATE
-- Rules : R4
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
BEGIN

    FOR rec IN (
        SELECT
            c.course_id,
            c.course_code,
            c.max_students,
            COUNT(e.enrollment_id) AS active_enrollments
        FROM courses c
        JOIN enrollments e
            ON c.course_id = e.course_id
        WHERE UPPER(e.status) = 'ACTIVE'
        GROUP BY
            c.course_id,
            c.course_code,
            c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    )
    LOOP

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            rec.course_code || ' has ' ||
            rec.active_enrollments || ' of ' ||
            rec.max_students || ' seats taken'
        );

    END LOOP;

END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table : Enrollments
-- Timing : BEFORE | Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R10
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN

    -- Check maintenance mode once before the entire DML statement

    IF trg_support_pkg.is_maintenance_mode() THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment operations are temporarily disabled'
        );

    END IF;

END;
/