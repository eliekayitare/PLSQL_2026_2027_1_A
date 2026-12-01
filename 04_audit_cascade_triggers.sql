--Phase 3: Audit, Cascade and Statement-Level Triggers 
-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R7
-- Author : Eric Kayihura | ID : 29719
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE
ON enrollments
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

--Testing Triggers
INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date,
    status)
VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
    1003, 101, SYSDATE,'Active');
    
UPDATE enrollments SET status = 'Dropped'
WHERE enrollment_id = 77;

DELETE FROM enrollments
WHERE enrollment_id = 77;

SELECT audit_id, enrollment_id, student_id, course_id, action, old_status,
    new_status, changed_by, changed_at
    FROM enrollment_audit ORDER BY audit_id DESC;

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table : STUDENTS
-- Timing : AFTER | Level: ROW
-- Events : UPDATE OF status
-- Rules : R8
-- Author : Eric Kayihura | ID : 29719
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status
ON students
FOR EACH ROW
BEGIN
    IF :OLD.status = 'Active'
       AND :NEW.status <> 'Active' THEN

        UPDATE enrollments
        SET status = 'Dropped'
        WHERE student_id = :NEW.student_id
          AND status = 'Active';

    END IF;
END;
/

--Test R8
UPDATE students
SET status = 'Inactive'
WHERE student_id = 1001;

SELECT student_id, status
FROM students
WHERE student_id = 1001;

SELECT enrollment_id, student_id, course_id, status
FROM enrollments
WHERE student_id = 1001;

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules : R4
-- Author : Eric Kayihura | ID : 29719
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status
ON enrollments
DECLARE
    v_course_id courses.course_id%TYPE;
    v_capacity  courses.max_students%TYPE;
    v_count     NUMBER;
BEGIN
    FOR c IN (
        SELECT course_id
        FROM courses
    )
    LOOP
        SELECT max_students
        INTO v_capacity
        FROM courses
        WHERE course_id = c.course_id;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE course_id = c.course_id
          AND status = 'Active';

        IF v_count > v_capacity THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_full,
                'Course ID ' || c.course_id ||
                ' has ' || v_count ||
                ' active enrollments but capacity is ' || v_capacity
            );
        END IF;
    END LOOP;
END;
/
--Test R4
INSERT INTO enrollments (enrollment_id, student_id, course_id,enrollment_date,status)
VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),1002,115,
    SYSDATE, 'Active');

-- ===========================================
-- TRIGGER : trg_test_mutating_capacity
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT
-- Rule : R4 (Test Only)
-- Purpose : Demonstrate ORA-04091 mutating-table error
-- Author : Eric Kayihura | ID : 29719
-- ===========================================
CREATE OR REPLACE TRIGGER trg_test_mutating_capacity
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_active_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_active_count
    FROM enrollments
    WHERE course_id = :NEW.course_id
      AND status = 'Active';
END;
/


INSERT INTO enrollments (enrollment_id, student_id, course_id)
SELECT (SELECT NVL(MAX(enrollment_id), 0) + 1
        FROM enrollments),
       1020,
       103
FROM dual;
    
-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R12
-- Author : Eric Kayihura | ID : 29719
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE
ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are blocked during maintenance mode.'
        );
    END IF;
END;
/

--Test R10
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('Maintenance mode is ON.');
END;
/
INSERT INTO enrollments ( enrollment_id, student_id, course_id, enrollment_date,
    status)
VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),1002,115,
    SYSDATE, 'Active');
    
