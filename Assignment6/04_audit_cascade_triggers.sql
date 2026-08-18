NAMES:INEZA HOPE
ID:20252SEN107

-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- PHASE 3: AUDIT AND CASCADE TRIGGERS



-- ===========================================
-- TRIGGER: trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER
-- Level   : ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rule    : R7
-- ===========================================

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
            new_status,
            new_score,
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
            :NEW.status,
            :NEW.score,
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
            old_score,
            old_grade,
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
            :OLD.score,
            :OLD.grade,
            USER,
            SYSTIMESTAMP
        );
    END IF;
END;
/


-- ===========================================
-- TRIGGER: trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER
-- Level   : ROW
-- Events  : UPDATE OF status
-- Rule    : R8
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
        'Enrollments changed to Dropped: ' || SQL%ROWCOUNT
    );
END;
/


-- ===========================================
-- TRIGGER: trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER
-- Level   : STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rule    : R4
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code  courses.course_code%TYPE;
    v_active_cnt   NUMBER;
    v_max_stu      NUMBER;
BEGIN
    SELECT c.course_code,
           cnt.active_cnt,
           c.max_students
    INTO v_course_code,
         v_active_cnt,
         v_max_stu
    FROM (
        SELECT course_id,
               COUNT(*) AS active_cnt
        FROM enrollments
        WHERE status = 'Active'
        GROUP BY course_id
    ) cnt
    JOIN courses c
      ON c.course_id = cnt.course_id
    WHERE cnt.active_cnt > c.max_students
      AND ROWNUM = 1;

    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_course_code || ' has ' ||
        v_active_cnt || ' active of ' ||
        v_max_stu
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;
END;
/


-- ===========================================
-- TRIGGER: trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rule    : R10
-- ===========================================

-- Statement-level trigger blocks the entire DML statement
-- when maintenance mode is enabled.

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are blocked during maintenance'
        );
    END IF;
END;
/
