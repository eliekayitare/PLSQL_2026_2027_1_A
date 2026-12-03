-- =========================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- File: 04_audit_cascade_triggers.sql
-- Student: Alaa Faheem Saeed Balhusn
-- Student ID: 28530
-- =========================================================

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Alaa Balhusn | ID: 28530
-- Part    : 3.1
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW

BEGIN

    -- INSERT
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

    -- UPDATE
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

    -- DELETE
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

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW
-- Events  : UPDATE OF STATUS
-- Rules   : R8
-- Author  : Alaa Balhusn | ID: 28530
-- Part    : 3.2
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
        SQL%ROWCOUNT ||
        ' active enrollments changed to Dropped for student ' ||
        :NEW.student_id
    );

END;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF STATUS
-- Rules   : R4
-- Author  : Alaa Balhusn | ID: 28530
-- Part    : 3.3
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments

DECLARE

BEGIN

    FOR r IN (
        SELECT
            c.course_code,
            c.max_students,
            COUNT(*) AS active_count
        FROM courses c
        JOIN enrollments e
            ON c.course_id = e.course_id
        WHERE e.status = 'Active'
        GROUP BY
            c.course_id,
            c.course_code,
            c.max_students
        HAVING COUNT(*) > c.max_students
    )
    LOOP

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' ||
            r.active_count || ' of ' ||
            r.max_students || ' seats taken'
        );

    END LOOP;

END;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Alaa Balhusn | ID: 28530
-- Part    : 3.4
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments

BEGIN

    -- Statement-level check prevents all enrollment
    -- modifications while maintenance mode is enabled.

    IF trg_support_pkg.is_maintenance_mode THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment operations are disabled'
        );

    END IF;

END;
/
--===========================================
--Compilation Verfication
--===========================================
SELECT
    trigger_name,
    status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;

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

--=====================================
--Testing
--=====================================
--Test 1: R7 Audit Trigger
SET SERVEROUTPUT ON;

SAVEPOINT phase3_r7_update;

DECLARE
    v_enrollment_id NUMBER;
    v_action        CHAR(1);
    v_user          VARCHAR2(30);
    v_changed_at    TIMESTAMP;

BEGIN
    -- Find an existing enrollment
    SELECT MIN(enrollment_id)
    INTO v_enrollment_id
    FROM enrollments;

    -- Update the enrollment
    UPDATE enrollments
    SET status = status
    WHERE enrollment_id = v_enrollment_id;

    -- Check the audit record
    SELECT action, changed_by, changed_at
    INTO v_action, v_user, v_changed_at
    FROM enrollment_audit
    WHERE enrollment_id = v_enrollment_id
      AND action = 'U'
    ORDER BY audit_id DESC
    FETCH FIRST 1 ROW ONLY;

    DBMS_OUTPUT.PUT_LINE('R7 - UPDATE AUDIT TEST');
    DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_enrollment_id);
    DBMS_OUTPUT.PUT_LINE('Audit Action: ' || v_action);
    DBMS_OUTPUT.PUT_LINE('Changed By: ' || v_user);
    DBMS_OUTPUT.PUT_LINE('Changed At: ' || TO_CHAR(v_changed_at));

    IF v_action = 'U' THEN
        DBMS_OUTPUT.PUT_LINE('PASS: UPDATE recorded successfully');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: UPDATE audit record missing');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('FAIL: Audit record not found');

    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/

SELECT *
FROM enrollment_audit
WHERE action = 'U'
ORDER BY audit_id DESC
FETCH FIRST 5 ROWS ONLY;

ROLLBACK TO phase3_r7_update;

SET SERVEROUTPUT ON;
--INSERT
SAVEPOINT phase3_r7_insert;

DECLARE
    v_student_id   NUMBER;
    v_course_id    NUMBER;
    v_enrollment_id NUMBER;
    v_action       CHAR(1);

BEGIN
    -- Find an Active student and an available course
    SELECT s.student_id, c.course_id
    INTO v_student_id, v_course_id
    FROM students s
    CROSS JOIN courses c
    WHERE s.status = 'Active'
      AND NOT REGEXP_LIKE(c.course_code, '5[0-9]{2}$')
      AND NOT EXISTS (
          SELECT 1
          FROM enrollments e
          WHERE e.student_id = s.student_id
            AND e.course_id = c.course_id
      )
      AND ROWNUM = 1;

    SELECT NVL(MAX(enrollment_id), 0) + 1
    INTO v_enrollment_id
    FROM enrollments;

    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id,
        status,
        score
    )
    VALUES (
        v_enrollment_id,
        v_student_id,
        v_course_id,
        'Active',
        85
    );

    SELECT action
    INTO v_action
    FROM enrollment_audit
    WHERE enrollment_id = v_enrollment_id
      AND action = 'I';

    DBMS_OUTPUT.PUT_LINE('R7 - INSERT AUDIT TEST');
    DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_enrollment_id);
    DBMS_OUTPUT.PUT_LINE('Audit Action: ' || v_action);

    IF v_action = 'I' THEN
        DBMS_OUTPUT.PUT_LINE('PASS: INSERT recorded successfully');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: INSERT audit record missing');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/
SELECT *
FROM enrollment_audit
WHERE action = 'I'
ORDER BY audit_id DESC;

ROLLBACK TO phase3_r7_insert;
--DELETE
SET SERVEROUTPUT ON;

SAVEPOINT phase3_r7_delete;

DECLARE
    v_enrollment_id NUMBER;
    v_action CHAR(1);
BEGIN
    SELECT MIN(enrollment_id)
    INTO v_enrollment_id
    FROM enrollments;

    DELETE FROM enrollments
    WHERE enrollment_id = v_enrollment_id;

    SELECT action
    INTO v_action
    FROM enrollment_audit
    WHERE enrollment_id = v_enrollment_id
      AND action = 'D'
    ORDER BY audit_id DESC
    FETCH FIRST 1 ROW ONLY;

    DBMS_OUTPUT.PUT_LINE('R7 - DELETE AUDIT TEST');
    DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_enrollment_id);
    DBMS_OUTPUT.PUT_LINE('Audit Action: ' || v_action);
    DBMS_OUTPUT.PUT_LINE('PASS: DELETE recorded successfully');

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('FAIL: No DELETE audit record found');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/

ROLLBACK TO phase3_r7_delete;

--TEST 2: R8 Student status cascade
SET SERVEROUTPUT ON;

SAVEPOINT phase3_r8;
DECLARE
    v_student_id NUMBER;
    v_before NUMBER;
    v_after NUMBER;
BEGIN
    SELECT student_id
    INTO v_student_id
    FROM (
        SELECT student_id
        FROM enrollments
        WHERE status = 'Active'
        GROUP BY student_id
        ORDER BY student_id
    )
    WHERE ROWNUM = 1;

    SELECT COUNT(*)
    INTO v_before
    FROM enrollments
    WHERE student_id = v_student_id
      AND status = 'Active';

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = v_student_id;

    SELECT COUNT(*)
    INTO v_after
    FROM enrollments
    WHERE student_id = v_student_id
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE('R8 - STATUS CASCADE TEST');
    DBMS_OUTPUT.PUT_LINE('Student ID: ' || v_student_id);
    DBMS_OUTPUT.PUT_LINE('Active enrollments before: ' || v_before);
    DBMS_OUTPUT.PUT_LINE('Active enrollments after: ' || v_after);

    IF v_after = 0 AND v_before > 0 THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Active enrollments changed to Dropped');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Cascade did not work as expected');
    END IF;
END;
/

ROLLBACK TO phase3_r8;

--TEST 3: R4 Course capacity protection
SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    c.max_students -
        COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_code, c.max_students
ORDER BY seats_left DESC;

SET SERVEROUTPUT ON;

SAVEPOINT phase3_r4;

BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id,
        enrollment_date,
        status,
        score
    )
    SELECT
        (SELECT NVL(MAX(enrollment_id), 0) FROM enrollments)
            + ROW_NUMBER() OVER (ORDER BY s.student_id),
        s.student_id,
        114,
        SYSDATE,
        'Active',
        85
    FROM (
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.course_id = 114
          )
        ORDER BY s.student_id
        FETCH FIRST 44 ROWS ONLY
    ) s;

    DBMS_OUTPUT.PUT_LINE('FAIL: Capacity violation was not rejected');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20103 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Capacity violation rejected');
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
        END IF;
END;
/

ROLLBACK TO phase3_r4;

--TESTING 4: R4 Maintenance Mode.
SET SERVEROUTPUT ON;

SAVEPOINT phase3_r10;

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT MIN(enrollment_id)
    INTO v_enrollment_id
    FROM enrollments;

    trg_support_pkg.set_maintenance_mode(TRUE);

    -- Test INSERT
    BEGIN
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id,
            enrollment_date, status
        )
        SELECT
            (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
            student_id, course_id, SYSDATE, 'Active'
        FROM enrollments
        WHERE enrollment_id = v_enrollment_id;

        DBMS_OUTPUT.PUT_LINE('FAIL: INSERT was allowed');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20108 THEN
                DBMS_OUTPUT.PUT_LINE('PASS: INSERT blocked');
            ELSE
                DBMS_OUTPUT.PUT_LINE('INSERT ERROR: ' || SQLERRM);
            END IF;
    END;

    -- Test UPDATE
    BEGIN
        UPDATE enrollments
        SET status = status
        WHERE enrollment_id = v_enrollment_id;

        DBMS_OUTPUT.PUT_LINE('FAIL: UPDATE was allowed');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20108 THEN
                DBMS_OUTPUT.PUT_LINE('PASS: UPDATE blocked');
            ELSE
                DBMS_OUTPUT.PUT_LINE('UPDATE ERROR: ' || SQLERRM);
            END IF;
    END;

    -- Test DELETE
    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = v_enrollment_id;

        DBMS_OUTPUT.PUT_LINE('FAIL: DELETE was allowed');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20108 THEN
                DBMS_OUTPUT.PUT_LINE('PASS: DELETE blocked');
            ELSE
                DBMS_OUTPUT.PUT_LINE('DELETE ERROR: ' || SQLERRM);
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);

EXCEPTION
    WHEN OTHERS THEN
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('TEST ERROR: ' || SQLERRM);
END;
/

ROLLBACK TO phase3_r10;
--============================================
--Phase 3 mutating-table demonstration (ORA-04091).
CREATE OR REPLACE TRIGGER trg_mutating_demo
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments;
END;
/

SET SERVEROUTPUT ON;

SAVEPOINT phase3_mutating_demo;

BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id,
        enrollment_date,
        status,
        score
    )
    SELECT
        99999,
        student_id,
        114,
        SYSDATE,
        'Active',
        85
    FROM students
    WHERE student_id = 1001;

    DBMS_OUTPUT.PUT_LINE('INSERT completed unexpectedly');

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Expected error: ' || SQLERRM);
END;
/

DROP TRIGGER trg_mutating_demo;
SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;
--=================================================
--END OF PHASE 3
--=================================================