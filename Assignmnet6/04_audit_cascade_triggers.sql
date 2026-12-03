--------------------------------------------------------------------------------
-- Script: 04_audit_cascade_triggers.sql
-- Purpose: AFTER/BEFORE row and statement triggers for auditing, status
--          cascades, capacity enforcement, and maintenance mode (R4, R7, R8, R10)
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

-- TRIGGER: trg_enrollments_audit
-- Table  : ENROLLMENTS
-- Timing : AFTER   Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R7
-- Author : Atuheire Jean Fiacre | ID: 27391
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action CHAR(1);
    v_enr_id enrollments.enrollment_id%TYPE;
    v_stu_id enrollments.student_id%TYPE;
    v_crs_id enrollments.course_id%TYPE;
BEGIN
    IF INSERTING THEN
        v_action := 'I';
        v_enr_id := :NEW.enrollment_id;
        v_stu_id := :NEW.student_id;
        v_crs_id := :NEW.course_id;
    ELSIF UPDATING THEN
        v_action := 'U';
        v_enr_id := :NEW.enrollment_id;
        v_stu_id := :NEW.student_id;
        v_crs_id := :NEW.course_id;
    ELSE
        v_action := 'D';
        v_enr_id := :OLD.enrollment_id;
        v_stu_id := :OLD.student_id;
        v_crs_id := :OLD.course_id;
    END IF;

    INSERT INTO enrollment_audit (
        audit_id, enrollment_id, student_id, course_id, action,
        old_status, new_status, old_score, new_score, old_grade, new_grade
    ) VALUES (
        enrollment_audit_seq.NEXTVAL, v_enr_id, v_stu_id, v_crs_id, v_action,
        :OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade
    );
END;
/

-- TRIGGER: trg_students_status_cascade
-- Table  : STUDENTS
-- Timing : AFTER   Level: ROW
-- Events : UPDATE OF status
-- Rules  : R8
-- Author : Atuheire Jean Fiacre | ID: 27391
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
        'Cascade R8: ' || SQL%ROWCOUNT || ' Active enrollment(s) set to Dropped for student '
        || :NEW.student_id
    );
END;
/

-- TRIGGER: trg_enrollments_capacity
-- Table  : ENROLLMENTS
-- Timing : AFTER   Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules  : R4
-- Author : Atuheire Jean Fiacre | ID: 27391
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
    v_active_cnt  NUMBER;
    v_max_stu     courses.max_students%TYPE;
BEGIN
    FOR r_full IN (
        SELECT c.course_code,
               COUNT(e.enrollment_id) AS active_cnt,
               c.max_students
        FROM courses c
        JOIN enrollments e
            ON c.course_id = e.course_id
        WHERE e.status = 'Active'
        GROUP BY c.course_id, c.course_code, c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    ) LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r_full.course_code || ' has ' || r_full.active_cnt
            || ' active enrollments (max ' || r_full.max_students || ')'
        );
    END LOOP;
END;
/

-- TRIGGER: trg_enrollments_maintenance
-- Table  : ENROLLMENTS
-- Timing : BEFORE   Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R10
-- Author : Atuheire Jean Fiacre | ID: 27391
/*
   Why statement-level: Maintenance mode applies to the whole DML statement
   against ENROLLMENTS rather than per-row data values, so checking once at
   statement start rejects the entire statement immediately without wasted
   row-level work or partial state changes.
*/
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'DML blocked while maintenance mode is ON'
        );
    END IF;
END;
/