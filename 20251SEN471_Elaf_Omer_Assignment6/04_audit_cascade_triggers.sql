-- 3.1 trg_enrollments_audit (Rule R7)
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
/*
TRIGGER: trg_enrollments_audit
Table  : ENROLLMENTS
Timing : AFTER  Level: ROW
Events : INSERT OR UPDATE OR DELETE
Rules  : R7
Author : [Your Name]  ID: [Your ID]
*/
DECLARE
    v_action CHAR(1);
BEGIN
    IF INSERTING THEN
        v_action := 'I';
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade
        ) VALUES (
            enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, v_action,
            NULL, :NEW.status, NULL, :NEW.score, NULL, :NEW.grade
        );
    ELSIF UPDATING THEN
        v_action := 'U';
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade
        ) VALUES (
            enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, v_action,
            :OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade
        );
    ELSIF DELETING THEN
        v_action := 'D';
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade
        ) VALUES (
            enrollment_audit_seq.NEXTVAL, :OLD.enrollment_id, :OLD.student_id, :OLD.course_id, v_action,
            :OLD.status, NULL, :OLD.score, NULL, :OLD.grade, NULL
        );
    END IF;
END;
/

-- 3.2 trg_students_status_cascade (Rule R8)
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
/*
TRIGGER: trg_students_status_cascade
Table  : STUDENTS
Timing : AFTER  Level: ROW (with WHEN)
Events : UPDATE OF status
Rules  : R8
Author : [Your Name]  ID: [Your ID]
*/
BEGIN
    UPDATE enrollments
       SET status = 'Dropped'
     WHERE student_id = :NEW.student_id
       AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Cascade R8: ' || SQL%ROWCOUNT || ' Active enrollment(s) set to Dropped for student ' || :NEW.student_id
    );
END;
/

-- 3.3 trg_enrollments_capacity (Rule R4)
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
/*
TRIGGER: trg_enrollments_capacity
Table  : ENROLLMENTS
Timing : AFTER  Level: STATEMENT
Events : INSERT OR UPDATE OF status
Rules  : R4
Author : [Your Name]  ID: [Your ID]
*/
DECLARE
    v_course_code  courses.course_code%TYPE;
    v_max_students courses.max_students%TYPE;
    v_active_count NUMBER;
BEGIN
    SELECT c.course_code, c.max_students, COUNT(e.enrollment_id)
      INTO v_course_code, v_max_students, v_active_count
      FROM courses c
      JOIN enrollments e ON c.course_id = e.course_id
     WHERE e.status = 'Active'
     GROUP BY c.course_id, c.course_code, c.max_students
    HAVING COUNT(e.enrollment_id) > c.max_students
     FETCH FIRST 1 ROW ONLY;

    -- If a row is returned, capacity was exceeded
    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_course_code || ' has ' || v_active_count || ' of ' || v_max_students || ' seats taken'
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL; -- All courses within capacity
END;
/


-- 3.4 trg_enrollments_maintenance (Rule R10)
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
/*
TRIGGER: trg_enrollments_maintenance
Table  : ENROLLMENTS
Timing : BEFORE  Level: STATEMENT
Events : INSERT OR UPDATE OR DELETE
Rules  : R10
Author : [Your Name]  ID: [Your ID]
*/
BEGIN
    -- Statement-level BEFORE is ideal here because maintenance mode is a global
    -- session/system flag independent of row values; checking once before any
    -- row processing avoids redundant per-row checks and fails immediately even
    -- if 0 rows match the DML predicate.
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'DML operation rejected'
        );
    END IF;
END;
/