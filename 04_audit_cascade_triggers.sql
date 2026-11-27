SET SERVEROUTPUT ON;

-- ============================================================================
-- PART 1: COMPILE ALL FOUR PHASE 3 TRIGGERS
-- ============================================================================

-- 3.1 trg_enrollments_audit (Rule R7 - 8 pts)
CREATE OR REPLACE TRIGGER system.trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON system.enrollments
FOR EACH ROW
DECLARE
    v_action        CHAR(1);
    v_enrollment_id system.enrollments.enrollment_id%TYPE;
    v_student_id    system.enrollments.student_id%TYPE;
    v_course_id     system.enrollments.course_id%TYPE;
BEGIN
    IF INSERTING THEN
        v_action        := 'I';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
    ELSIF UPDATING THEN
        v_action        := 'U';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
    ELSIF DELETING THEN
        v_action        := 'D';
        v_enrollment_id := :OLD.enrollment_id;
        v_student_id    := :OLD.student_id;
        v_course_id     := :OLD.course_id;
    END IF;

    INSERT INTO system.enrollment_audit (
        audit_id, enrollment_id, student_id, course_id, action,
        old_status, new_status, old_score, new_score, old_grade, new_grade,
        changed_by, changed_at
    ) VALUES (
        system.enrollment_audit_seq.NEXTVAL, v_enrollment_id, v_student_id, v_course_id, v_action,
        :OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade,
        USER, SYSTIMESTAMP
    );
END;
/

-- 3.2 trg_students_status_cascade (Rule R8 - 6 pts)
CREATE OR REPLACE TRIGGER system.trg_students_status_cascade
AFTER UPDATE OF status ON system.students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE system.enrollments
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        SQL%ROWCOUNT || ' active enrollment(s) set to Dropped for student ID: ' || :NEW.student_id
    );
END;
/

-- 3.3 trg_enrollments_capacity (Rule R4 - 6 pts)
CREATE OR REPLACE TRIGGER system.trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON system.enrollments
DECLARE
    v_course_name system.courses.course_name%TYPE;
BEGIN
    SELECT c.course_name
    INTO v_course_name
    FROM system.courses c
    JOIN system.enrollments e ON c.course_id = e.course_id
    WHERE e.status = 'Active'
    GROUP BY c.course_id, c.course_name, c.max_students
    HAVING COUNT(*) > c.max_students
    FETCH FIRST 1 ROW ONLY;

    system.trg_support_pkg.raise_error(
        system.trg_support_pkg.c_err_course_full,
        'Course capacity exceeded for: ' || v_course_name
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;
END;
/

-- 3.4 trg_enrollments_maintenance (Rule R10 - 5 pts)
CREATE OR REPLACE TRIGGER system.trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON system.enrollments
BEGIN
    /*
     * Why a statement-level trigger is the right level for this rule:
     * Maintenance mode is a global system condition rather than a row-specific
     * data validation rule. Checking it once BEFORE the statement runs avoids
     * unnecessary per-row checks, blocks the action immediately (even if 0 rows
     * are affected), and stops cascaded updates before row triggers execute.
     */
    IF system.trg_support_pkg.is_maintenance_mode THEN
        RAISE_APPLICATION_ERROR(-20108, 'Operation rejected: System is in maintenance mode.');
    END IF;
END;
/

-- ============================================================================
-- PART 2: RUN ALL TESTS & PRINT RESULTS AT ONCE
-- ============================================================================

-- 1. Confirm all 4 triggers compiled cleanly
SELECT object_name, status
FROM user_objects
WHERE object_type = 'TRIGGER'
  AND object_name IN (
      'TRG_ENROLLMENTS_AUDIT',
      'TRG_STUDENTS_STATUS_CASCADE',
      'TRG_ENROLLMENTS_CAPACITY',
      'TRG_ENROLLMENTS_MAINTENANCE'
  )
ORDER BY object_name;

-- 2. Test 3.1 (Audit) & 3.2 (Cascade)
UPDATE system.students SET status = 'Suspended' WHERE student_id = 1001;

SELECT audit_id, enrollment_id, student_id, action, old_status, new_status
FROM system.enrollment_audit
ORDER BY audit_id DESC;

ROLLBACK;

-- 3. Test 3.3 (Capacity Rule R4) - Catches expected full-course error and prints it
DECLARE
    v_course_id system.courses.course_id%TYPE;
BEGIN
    SELECT MIN(course_id) INTO v_course_id FROM system.enrollments WHERE status = 'Active';
    UPDATE system.courses SET max_students = 1 WHERE course_id = v_course_id;

    INSERT INTO system.enrollments (enrollment_id, student_id, course_id, status)
    VALUES (system.enrollment_seq.NEXTVAL, 1006, v_course_id, 'Active');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('TEST 3.3 CAPACITY ERROR CAUGHT: ' || SQLERRM);
        ROLLBACK;
END;
/

-- 4. Test README Question 1 (Mutating Table ORA-04091) & Clean Up
CREATE OR REPLACE TRIGGER system.trg_enrollments_before_insert
BEFORE INSERT ON system.enrollments
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM system.enrollments WHERE course_id = :NEW.course_id;
END;
/

BEGIN
    INSERT INTO system.enrollments (enrollment_id, student_id, course_id, status)
    SELECT system.enrollment_seq.NEXTVAL, student_id, (SELECT MIN(course_id) FROM system.courses), 'Active'
    FROM system.students WHERE ROWNUM <= 2;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('README Q1 MUTATING TABLE ERROR CAUGHT: ' || SQLERRM);
        ROLLBACK;
END;
/

DROP TRIGGER system.trg_enrollments_before_insert;

-- 5. Test 3.4 (Maintenance Mode Rule R10) - Catches expected -20108 error and resets mode
BEGIN
    system.trg_support_pkg.set_maintenance_mode(TRUE);
    DELETE FROM system.enrollments WHERE ROWNUM = 1;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('TEST 3.4 MAINTENANCE ERROR CAUGHT: ' || SQLERRM);
        system.trg_support_pkg.set_maintenance_mode(FALSE);
        ROLLBACK;
END;
/
