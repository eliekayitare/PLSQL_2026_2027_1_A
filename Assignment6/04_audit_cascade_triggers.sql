-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 6 (Project): Guarding the Registrar Data - Triggers
-- Phase 3 : Audit, cascade and statement-level triggers (25 pts)
-- Script  : 04_audit_cascade_triggers.sql
-- Run as  : lecturer (XEPDB1), after 03_validation_triggers.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- No COMMIT or ROLLBACK inside any trigger. Every error goes through
-- trg_support_pkg.raise_error with a c_err_ constant.
-- The tests change data on purpose and each part ends with ROLLBACK.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ============================================================
-- PART A - README question 1
-- First I try rule R4 (capacity) in a ROW trigger, as the brief says,
-- and I test it with an INSERT ... SELECT. This trigger is only an
-- experiment: it is dropped again before the real triggers are made.
-- ============================================================
CREATE OR REPLACE TRIGGER trg_try_capacity_row
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_taken NUMBER;
    v_max   courses.max_students%TYPE;
BEGIN
    -- reads the table that is being changed -> mutating table
    SELECT COUNT(*)
    INTO   v_taken
    FROM   enrollments
    WHERE  course_id = :NEW.course_id
    AND    status    = 'Active';

    SELECT max_students INTO v_max FROM courses WHERE course_id = :NEW.course_id;

    IF v_taken >= v_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    'experiment: course ' || :NEW.course_id);
    END IF;
END trg_try_capacity_row;
/

-- INSERT ... SELECT with 3 rows: three Active students that are not
-- yet in course 115 (ENG101)
BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    SELECT enrollment_seq.NEXTVAL, student_id, 115
    FROM  (SELECT student_id
           FROM   students
           WHERE  status = 'Active'
           AND    student_id NOT IN (SELECT student_id
                                     FROM   enrollments
                                     WHERE  course_id = 115)
           ORDER BY student_id
           FETCH FIRST 3 ROWS ONLY);
    DBMS_OUTPUT.PUT_LINE('Experiment | the insert was accepted (no error)');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Experiment | SQLCODE = ' || SQLCODE);
        DBMS_OUTPUT.PUT_LINE('Experiment | ' || SQLERRM);
END;
/

ROLLBACK;

DROP TRIGGER trg_try_capacity_row;

-- ============================================================
-- PART B - the four triggers of Phase 3
-- ============================================================

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
-- Writes one row in ENROLLMENT_AUDIT for every inserted, updated or
-- deleted enrollment. It is AFTER, so it sees the final values after
-- the BEFORE triggers have cleaned them (rounded score, derived grade).
-- INSERT: old values are NULL. DELETE: new values are NULL.
-- changed_by and changed_at use the column defaults (USER, SYSTIMESTAMP).
-- The trigger only INSERTs into ENROLLMENT_AUDIT, it does not read
-- ENROLLMENTS, so there is no mutating-table problem.
-- ===========================================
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
            COALESCE(:NEW.enrollment_id, :OLD.enrollment_id),
            COALESCE(:NEW.student_id,    :OLD.student_id),
            COALESCE(:NEW.course_id,     :OLD.course_id),
            v_action,
            :OLD.status, :NEW.status,
            :OLD.score,  :NEW.score,
            :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
-- The WHEN clause makes the body run only when a student goes from
-- 'Active' to any other status. (The WHEN clause uses the literal
-- 'Active': it is plain SQL and cannot use package constants.)
-- The body sets the Active enrollments of that student to 'Dropped'.
-- These updates fire the ENROLLMENTS triggers too (audit, capacity,
-- maintenance), so every dropped enrollment is audited, and the
-- cascade is also stopped by maintenance mode.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
DECLARE
    c_dropped CONSTANT enrollments.status%TYPE := 'Dropped';
BEGIN
    UPDATE enrollments
    SET    status     = c_dropped
    WHERE  student_id = :NEW.student_id
    AND    status     = reg_constants_pkg.c_enrollment_active;

    DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now ' || :NEW.status
                         || ': ' || SQL%ROWCOUNT || ' enrollment(s) set to Dropped');
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
-- After the whole statement has finished, one GROUP BY / HAVING query
-- looks for a course with more Active enrollments than max_students.
-- If one is found the error is raised and Oracle undoes the whole
-- statement. This must be a statement-level trigger: a row trigger
-- cannot read ENROLLMENTS while the statement is changing it (ORA-04091,
-- see Part A). At statement level, after the change, the table is stable.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
BEGIN
    FOR r IN (SELECT c.course_code,
                     c.max_students,
                     COUNT(*) AS taken
              FROM   courses c
              JOIN   enrollments e ON e.course_id = c.course_id
              WHERE  e.status = reg_constants_pkg.c_enrollment_active
              GROUP BY c.course_id, c.course_code, c.max_students
              HAVING COUNT(*) > c.max_students
              FETCH FIRST 1 ROWS ONLY) LOOP
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    r.course_code || ' has ' || r.taken
                                    || ' of ' || r.max_students || ' seats taken');
    END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
-- Why statement level: the maintenance flag does not depend on any
-- row. One check before the statement starts is enough, and it
-- refuses the statement before any row is touched or any other row
-- trigger runs. A row trigger would repeat the same check for every
-- row and would only fail after the work had started.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
    END IF;
END trg_enrollments_maintenance;
/

-- ============================================================
-- Compile check: all 8 triggers VALID and ENABLED, no errors
-- ============================================================
COLUMN trigger_name   FORMAT A32
COLUMN table_name     FORMAT A12
COLUMN trigger_type   FORMAT A18
COLUMN enabled        FORMAT A8
COLUMN valid          FORMAT A7
COLUMN name           FORMAT A32
COLUMN text           FORMAT A80

SELECT t.trigger_name, t.table_name, t.trigger_type,
       t.status AS enabled, o.status AS valid
FROM   user_triggers t
JOIN   user_objects  o ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
ORDER BY t.table_name, t.trigger_name;

SELECT name, type, line, text
FROM   user_errors
WHERE  name LIKE 'TRG_%';

-- ============================================================
-- PART C - tests of Phase 3 (one block each; ROLLBACK at the end)
-- ============================================================

-- A1 (R7): INSERT, UPDATE and DELETE of one enrollment -> I, U, D rows
DECLARE
    v_id enrollments.enrollment_id%TYPE;
BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103)
    RETURNING enrollment_id INTO v_id;

    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_id;
    DELETE FROM enrollments WHERE enrollment_id = v_id;

    DBMS_OUTPUT.PUT_LINE('A1 | audit rows of enrollment ' || v_id || ':');
    FOR r IN (SELECT action, old_status, new_status, old_score, new_score,
                     old_grade, new_grade
              FROM   enrollment_audit
              WHERE  enrollment_id = v_id
              ORDER BY audit_id) LOOP
        DBMS_OUTPUT.PUT_LINE('   ' || r.action
                             || ' | status ' || NVL(r.old_status, '-') || ' -> ' || NVL(r.new_status, '-')
                             || ' | score ' || NVL(TO_CHAR(r.old_score), '-') || ' -> ' || NVL(TO_CHAR(r.new_score), '-')
                             || ' | grade ' || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-'));
    END LOOP;
END;
/

ROLLBACK;

-- A2 (R8): student 1049 becomes Suspended -> his Active enrollment is Dropped
DECLARE
    v_dropped NUMBER;
    v_audit   NUMBER;
BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

    SELECT COUNT(*) INTO v_dropped
    FROM   enrollments
    WHERE  student_id = 1049 AND status = 'Dropped';

    SELECT COUNT(*) INTO v_audit
    FROM   enrollment_audit
    WHERE  student_id = 1049 AND action = 'U' AND new_status = 'Dropped';

    DBMS_OUTPUT.PUT_LINE('A2 | Dropped enrollments of 1049: ' || v_dropped
                         || ', audit rows for them: ' || v_audit);
    IF v_audit >= 1 THEN
        DBMS_OUTPUT.PUT_LINE('A2 | PASS (the cascade was audited too)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('A2 | FAIL');
    END IF;
END;
/

-- A2b (R8): a student that is NOT Active changes status again -> the
-- WHEN clause stops the body (no message is printed)
BEGIN
    UPDATE students SET status = 'Graduated' WHERE student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('A2b | Suspended -> Graduated done, no cascade message above = WHEN works');
END;
/

ROLLBACK;

-- A3 (R4): course 115 limited to 3 seats, a 4th student is refused
DECLARE
    v_count NUMBER;
BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('A3 | FAIL | the insert was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('A3 | PASS | ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('A3 | FAIL | ' || SQLERRM);
            END IF;
    END;

    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  course_id = 115 AND student_id = 1020;
    DBMS_OUTPUT.PUT_LINE('A3 | rows of student 1020 in course 115 after the error: '
                         || v_count || ' (expected 0, the statement was undone)');
END;
/

ROLLBACK;

-- A3b (R4): an INSERT ... SELECT with several rows is checked as a whole
-- (the same statement that failed in Part A with the row trigger)
DECLARE
    v_rows NUMBER;
BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        SELECT enrollment_seq.NEXTVAL, student_id, 115
        FROM  (SELECT student_id
               FROM   students
               WHERE  status = 'Active'
               AND    student_id NOT IN (SELECT student_id
                                         FROM   enrollments
                                         WHERE  course_id = 115)
               ORDER BY student_id
               FETCH FIRST 3 ROWS ONLY);
        DBMS_OUTPUT.PUT_LINE('A3b | FAIL | the insert was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('A3b | PASS | ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('A3b | FAIL | ' || SQLERRM);
            END IF;
    END;

    SELECT COUNT(*) INTO v_rows FROM enrollments WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('A3b | enrollments in course 115 now: ' || v_rows || ' (expected 3)');
END;
/

ROLLBACK;

-- A4 (R10): maintenance mode on -> INSERT, UPDATE and DELETE are refused
DECLARE
    PROCEDURE try (p_label IN VARCHAR2, p_sql IN VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE p_sql;
        DBMS_OUTPUT.PUT_LINE('A4 ' || p_label || ' | FAIL | accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('A4 ' || p_label || ' | PASS | ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('A4 ' || p_label || ' | FAIL | ' || SQLERRM);
            END IF;
    END try;
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    try('INSERT', 'INSERT INTO enrollments (enrollment_id, student_id, course_id) '
                  || 'VALUES (enrollment_seq.NEXTVAL, 1010, 103)');
    try('UPDATE', 'UPDATE enrollments SET score = score WHERE enrollment_id = 1');
    try('DELETE', 'DELETE FROM enrollments WHERE enrollment_id = 75');
    trg_support_pkg.set_maintenance_mode(FALSE);   -- always switch it off again
END;
/

ROLLBACK;

-- ============================================================
-- Proof that everything was undone
-- ============================================================
SELECT (SELECT COUNT(*) FROM students)          AS students,
       (SELECT COUNT(*) FROM enrollments)       AS enrollments,
       (SELECT COUNT(*) FROM enrollment_audit)  AS audit_rows,
       (SELECT max_students FROM courses WHERE course_id = 115) AS course_115_seats,
       (SELECT status FROM students WHERE student_id = 1049)    AS status_1049
FROM   dual;
