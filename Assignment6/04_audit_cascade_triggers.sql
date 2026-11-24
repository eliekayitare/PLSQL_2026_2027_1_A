/*========================================================
  Trigger: trg_enrollments_audit
  Purpose: Record enrollment changes in ENROLLMENT_AUDIT
  Table: ENROLLMENTS
  Timing: AFTER
  Level: ROW
  Events: INSERT, UPDATE, DELETE
  Rules: R7
  Author: MUTWARE Shammah
  Student ID: 20253SEN015
========================================================*/

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, new_status, new_score, new_grade,
            changed_by, changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id, :NEW.student_id, :NEW.course_id,
            'I', :NEW.status, :NEW.score, :NEW.grade,
            USER, SYSTIMESTAMP
        );

    ELSIF UPDATING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, old_status, new_status,
            old_score, new_score, old_grade, new_grade,
            changed_by, changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id, :NEW.student_id, :NEW.course_id,
            'U', :OLD.status, :NEW.status,
            :OLD.score, :NEW.score, :OLD.grade, :NEW.grade,
            USER, SYSTIMESTAMP
        );

    ELSIF DELETING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, old_status, old_score, old_grade,
            changed_by, changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :OLD.enrollment_id, :OLD.student_id, :OLD.course_id,
            'D', :OLD.status, :OLD.score, :OLD.grade,
            USER, SYSTIMESTAMP
        );
    END IF;
END;
/
/*========================================================
  Trigger: trg_students_status_cascade
  Purpose: Drop active enrollments when student becomes inactive
  Table: STUDENTS
  Timing: AFTER
  Level: ROW
  Events: UPDATE OF STATUS
  Rules: R8
  Author: MUTWARE Shammah
  Student ID: 20253SEN015
========================================================*/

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
        'Enrollments dropped: ' || SQL%ROWCOUNT
    );
END;
/
/*========================================================
  Trigger: trg_enrollments_capacity
  Purpose: Prevent courses from exceeding maximum capacity
  Table: ENROLLMENTS
  Timing: AFTER
  Level: STATEMENT
  Events: INSERT, UPDATE OF STATUS
  Rules: R4
  Author: MUTWARE Shammah
  Student ID: 20253SEN015
========================================================*/

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
BEGIN
    FOR r IN (
        SELECT c.course_code,
               COUNT(e.enrollment_id) AS active_count,
               c.max_students
        FROM courses c
        JOIN enrollments e
          ON e.course_id = c.course_id
        WHERE e.status = 'Active'
        GROUP BY c.course_code, c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    )
    LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Course ' || r.course_code ||
            ' has ' || r.active_count ||
            ' active enrollments; maximum is ' || r.max_students
        );
    END LOOP;
END;
/
/*========================================================
  Trigger: trg_enrollments_maintenance
  Purpose: Block enrollment changes during maintenance
  Table: ENROLLMENTS
  Timing: BEFORE
  Level: STATEMENT
  Events: INSERT, UPDATE, DELETE
  Rules: R10
  Author: MUTWARE Shammah
  Student ID: 20253SEN015
========================================================*/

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