SET SERVEROUTPUT ON;

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- AFTER means the audit row shows the final values, after the BEFORE triggers have cleaned the
-- row. INSERTING, UPDATING and DELETING give the action letter. On an INSERT every :OLD value
-- is NULL and on a DELETE every :NEW value is NULL, so NVL picks the ids from whichever exists.
-- The trigger only writes to ENROLLMENT_AUDIT, never to ENROLLMENTS, so nothing is mutating.
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action CHAR(1);
BEGIN
    IF INSERTING THEN
        v_action := 'I';
    ELSIF UPDATING THEN
        v_action := 'U';
    ELSE
        v_action := 'D';
    END IF;

    INSERT INTO enrollment_audit
           (audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade)
    VALUES (enrollment_audit_seq.NEXTVAL,
            NVL(:NEW.enrollment_id, :OLD.enrollment_id),
            NVL(:NEW.student_id,    :OLD.student_id),
            NVL(:NEW.course_id,     :OLD.course_id),
            v_action,
            :OLD.status, :NEW.status,
            :OLD.score,  :NEW.score,
            :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The WHEN clause makes the body run only when a student goes from 'Active' to another status.
-- A WHEN clause cannot use PL/SQL expressions such as package constants, so 'Active' is typed
-- there as a literal; inside the body the constant is used. The updates of ENROLLMENTS made
-- here fire the ENROLLMENTS triggers themselves (maintenance, audit and capacity).
-- SQL%ROWCOUNT is read straight after the UPDATE, before any other statement can change it.
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
    SET    status = 'Dropped'
    WHERE  student_id = :NEW.student_id
    AND    status = reg_constants_pkg.c_enrollment_active;

    DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ': ' || SQL%ROWCOUNT
                         || ' enrollment(s) set to Dropped');
END trg_students_status_cascade;
/


-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- A statement-level trigger runs once, after all the rows of the statement are in place, and
-- may read ENROLLMENTS freely. One GROUP BY / HAVING query finds any course whose Active
-- enrollments exceed max_students and the first one found raises -20103. The error undoes the
-- whole INSERT or UPDATE statement, including the audit rows its row triggers wrote.
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    FOR rec IN (SELECT c.course_code,
                       c.max_students,
                       COUNT(*) AS active_count
                FROM   enrollments e
                JOIN   courses c ON c.course_id = e.course_id
                WHERE  e.status = reg_constants_pkg.c_enrollment_active
                GROUP BY c.course_id, c.course_code, c.max_students
                HAVING COUNT(*) > c.max_students
                ORDER BY c.course_code) LOOP
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    rec.course_code || ' has ' || rec.active_count
                                    || ' of ' || rec.max_students || ' seats taken');
    END LOOP;
END trg_enrollments_capacity;
/