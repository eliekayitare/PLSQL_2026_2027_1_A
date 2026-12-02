
-- ============================================================
-- ASSIGNMENT 6 - PHASE 3
-- AUDIT, CASCADE, CAPACITY AND MAINTENANCE TRIGGERS
-- Student ID: 29820
-- Student: Arnold Gusenga
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- TRIGGER 5: ENROLLMENT AUDIT
-- Rule R7
-- Records every INSERT, UPDATE and DELETE.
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

SHOW ERRORS TRIGGER trg_enrollments_audit;


-- ============================================================
-- TRIGGER 6: STUDENT STATUS CASCADE
-- Rule R8
-- When a student moves from Active to another status,
-- all their active enrollments become Dropped.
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

END;
/

SHOW ERRORS TRIGGER trg_students_status_cascade;


-- ============================================================
-- TRIGGER 7: ENROLLMENT CAPACITY
-- Rule R4
-- Checks capacity after the entire SQL statement completes.
-- This avoids the mutating-table problem.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN

    FOR r IN (
        SELECT
            c.course_id,
            c.course_code,
            c.max_students,
            COUNT(e.enrollment_id) AS active_enrollments
        FROM courses c
        JOIN enrollments e
          ON e.course_id = c.course_id
        WHERE e.status = 'Active'
        GROUP BY
            c.course_id,
            c.course_code,
            c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    )
    LOOP

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Course ' || r.course_code ||
            ' has ' || r.active_enrollments ||
            ' active enrollments but capacity is ' ||
            r.max_students
        );

    END LOOP;

END;
/

SHOW ERRORS TRIGGER trg_enrollments_capacity;


-- ============================================================
-- TRIGGER 8: MAINTENANCE MODE
-- Rule R10
-- Blocks enrollment INSERT, UPDATE and DELETE while
-- maintenance mode is ON.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN

    IF trg_support_pkg.is_maintenance_mode THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment table is under maintenance'
        );

    END IF;

END;
/

SHOW ERRORS TRIGGER trg_enrollments_maintenance;


-- ============================================================
-- PHASE 3: VERIFY ALL EIGHT TRIGGERS
-- ============================================================

SELECT
    trigger_name,
    status,
    trigger_type,
    triggering_event
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;


-- ============================================================
-- CHECK FOR COMPILATION ERRORS
-- ============================================================

SELECT
    name,
    type,
    line,
    position,
    text
FROM user_errors
WHERE name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY name, sequence;
