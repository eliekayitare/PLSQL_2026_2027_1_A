DESC ENROLLMENTS;

DESC ENROLLMENT_AUDIT;

DESC STUDENTS;

DESC COURSES;

SELECT text
FROM user_source
WHERE name = 'TRG_SUPPORT_PKG'
  AND type = 'PACKAGE'
ORDER BY line;



-- ============================================================
-- FILE: 04_audit_cascade_triggers.sql
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- AUTHOR: Umutoni Hussina
-- STUDENT ID: 28222
-- ============================================================


-- ------------------------------------------------------------
-- TRIGGER 1: TRG_ENROLLMENTS_AUDIT
-- TABLE: ENROLLMENTS
-- TIMING: AFTER
-- LEVEL: ROW
-- EVENTS: INSERT, UPDATE, DELETE
-- RULE: Record every enrollment change in ENROLLMENT_AUDIT.
-- ------------------------------------------------------------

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


-- ------------------------------------------------------------
-- TRIGGER 2: TRG_STUDENTS_STATUS_CASCADE
-- TABLE: STUDENTS
-- TIMING: AFTER
-- LEVEL: ROW
-- EVENT: UPDATE OF STATUS
-- RULE: When an Active student becomes non-Active,
--       automatically drop their active enrollments.
-- ------------------------------------------------------------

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
        SQL%ROWCOUNT || ' active enrollment(s) dropped.'
    );

END;
/


-- ------------------------------------------------------------
-- TRIGGER 3: TRG_ENROLLMENTS_CAPACITY
-- TABLE: ENROLLMENTS
-- TIMING: AFTER
-- LEVEL: STATEMENT
-- EVENTS: INSERT, UPDATE OF STATUS
-- RULE: No course may have more Active enrollments
--       than its maximum capacity.
-- ------------------------------------------------------------

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
    v_active_count NUMBER;
    v_max_students courses.max_students%TYPE;
BEGIN

    FOR r IN (
        SELECT
            c.course_code,
            c.max_students,
            COUNT(e.enrollment_id) AS active_count
        FROM courses c
        JOIN enrollments e
          ON e.course_id = c.course_id
        WHERE e.status = 'Active'
        GROUP BY c.course_id, c.course_code, c.max_students
        HAVING c.max_students IS NOT NULL
           AND COUNT(e.enrollment_id) > c.max_students
    )
    LOOP

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Course ' || r.course_code ||
            ' has ' || r.active_count ||
            ' active enrollments; capacity is ' ||
            r.max_students
        );

    END LOOP;

END;
/


-- ------------------------------------------------------------
-- TRIGGER 4: TRG_ENROLLMENTS_MAINTENANCE
-- TABLE: ENROLLMENTS
-- TIMING: BEFORE
-- LEVEL: STATEMENT
-- EVENTS: INSERT, UPDATE, DELETE
-- RULE: Block enrollment changes during maintenance mode.
-- ------------------------------------------------------------

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN

    IF trg_support_pkg.is_maintenance_mode THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are blocked during maintenance.'
        );

    END IF;

END;
/

-- ============================================================
-- END OF PHASE 3 TRIGGER CREATION
-- ============================================================
