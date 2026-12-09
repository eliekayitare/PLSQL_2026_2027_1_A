-- ===========================================
-- script  : 04_audit_cascade_triggers
-- purpose : AFTER triggers for audit trail, status cascade, capacity guard
--           and maintenance mode
-- rules   : r4, r7–r10
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- TRIGGER trg_enrollments_audit
-- Fires AFTER INSERT, UPDATE, or DELETE on ENROLLMENTS (row level).
-- Writes one row to enrollment_audit for every change.
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO enrollment_audit
            (audit_id, enrollment_id, student_id, course_id, action,
             new_status, new_score, new_grade)
        VALUES
            (enrollment_audit_seq.nextval,
             :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, 'I',
             :NEW.status, :NEW.score, :NEW.grade);

    ELSIF UPDATING THEN
        INSERT INTO enrollment_audit
            (audit_id, enrollment_id, student_id, course_id, action,
             old_status, new_status, old_score, new_score, old_grade, new_grade)
        VALUES
            (enrollment_audit_seq.nextval,
             :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, 'U',
             :OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade);

    ELSIF DELETING THEN
        INSERT INTO enrollment_audit
            (audit_id, enrollment_id, student_id, course_id, action,
             old_status, old_score, old_grade)
        VALUES
            (enrollment_audit_seq.nextval,
             :OLD.enrollment_id, :OLD.student_id, :OLD.course_id, 'D',
             :OLD.status, :OLD.score, :OLD.grade);
    END IF;
END trg_enrollments_audit;
/

-- TRIGGER trg_students_status_cascade
-- Fires AFTER UPDATE OF status on STUDENTS (row level).
-- When a student transitions from Active to any other status,
-- all their Active enrollments are dropped automatically.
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
        'Cascade: dropped ' || SQL%ROWCOUNT ||
        ' enrollment(s) for student ' || :NEW.student_id
    );
END trg_students_status_cascade;
/

-- TRIGGER trg_enrollments_capacity
-- Fires AFTER INSERT or UPDATE OF status on ENROLLMENTS (statement level).
-- Statement level avoids a mutating-table error because we query ENROLLMENTS
-- after all row-level triggers for the statement have fired.
-- Raises an error if any course is now over capacity.
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    FOR r IN (
        SELECT c.course_code, c.max_students, COUNT(*) AS active_count
          FROM courses c
          JOIN enrollments e ON e.course_id = c.course_id AND e.status = 'Active'
         GROUP BY c.course_code, c.max_students
        HAVING COUNT(*) > c.max_students
    ) LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' || r.active_count ||
            ' active of max ' || r.max_students
        );
    END LOOP;
END trg_enrollments_capacity;
/

-- TRIGGER trg_enrollments_maintenance
-- Fires BEFORE INSERT, UPDATE or DELETE on ENROLLMENTS (statement level).
-- Blocks all DML when maintenance mode is enabled.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'ENROLLMENTS table is locked'
        );
    END IF;
END trg_enrollments_maintenance;
/

-- Validity check
SELECT trigger_name, trigger_type, triggering_event, status
  FROM user_triggers
 WHERE trigger_name IN (
     'TRG_ENROLLMENTS_AUDIT',
     'TRG_STUDENTS_STATUS_CASCADE',
     'TRG_ENROLLMENTS_CAPACITY',
     'TRG_ENROLLMENTS_MAINTENANCE'
 )
 ORDER BY trigger_name;
