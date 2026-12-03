Phase 2: Row-Level Validation Triggers, BEFORE
2.1  trg_students_validate.


-- =========================================================
-- TRIGGER : trg_students_validate
-- Purpose : Clean and validate student names, email and status
-- Table   : STUDENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Gisele Dushimimana | ID: 26710
-- =========================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Clean student names
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- Clean email
    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));
    END IF;

    -- Set missing status to Active
    IF :NEW.status IS NULL OR TRIM(:NEW.status) IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    -- Validate email
    IF :NEW.email IS NULL
       OR NOT REGEXP_LIKE(
           :NEW.email,
           '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'
       )
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student email address'
        );
    END IF;

    -- Validate student status
    IF :NEW.status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;

END;
/

Test:


SET SERVEROUTPUT ON;

DECLARE
    v_count NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== STUDENT TRIGGER TEST =====');

    -- Test 1: Clean names and email
    INSERT INTO students (
        student_id, first_name, last_name, email, status
    )
    VALUES (
        99999, '  alice  ', '  MUKAMANA  ',
        ' ALICE@EXAMPLE.COM ', NULL
    );

    SELECT COUNT(*)
    INTO v_count
    FROM students
    WHERE student_id = 99999
      AND first_name = 'Alice'
      AND last_name = 'Mukamana'
      AND email = 'alice@example.com'
      AND status = 'Active';

    IF v_count = 1 THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Names, email and default status cleaned');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Data cleaning');
    END IF;

    -- Test 2: Reject invalid email
    BEGIN
        INSERT INTO students (
            student_id, first_name, last_name, email, status
        )
        VALUES (
            99998, 'Test', 'Student', 'invalid-email', 'Active'
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid email accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20101 THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid email rejected');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                RAISE;
            END IF;
    END;

    -- Test 3: Reject invalid status
    BEGIN
        INSERT INTO students (
            student_id, first_name, last_name, email, status
        )
        VALUES (
            99997, 'Test', 'Student',
            'test@example.com', 'Inactive'
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid status accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20101 THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid status rejected');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                RAISE;
            END IF;
    END;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('===== TEST COMPLETED =====');
END;
/

2.2  trg_enrollments_before_insert. 


-- =========================================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : Set missing enrollment values and validate
--           student status and GPA for 500-level courses
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
--  Author  : Gisele Dushimimana | ID: 26710
-- =========================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- R2: Fill missing enrollment date and status
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL OR TRIM(:NEW.status) IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Look up student status and GPA
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    -- Look up course code
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    -- Reject enrollment if student is not Active
    IF v_student_status IS NULL
       OR UPPER(TRIM(v_student_status)) <> 'ACTIVE'
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID: ' || :NEW.student_id
        );
    END IF;

    -- Reject GPA below 3.0 for 500-level courses
    IF REGEXP_LIKE(v_course_code, '^[A-Z]+5[0-9]{2}$')
       AND v_student_gpa < 3.0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA is ' || v_student_gpa ||
            ' for course ' || v_course_code
        );
    END IF;

END;
/

Test:



SET SERVEROUTPUT ON;

DECLARE
    v_date   DATE;
    v_status VARCHAR2(20);
BEGIN
    SAVEPOINT phase22_test;

    DBMS_OUTPUT.PUT_LINE('===== PHASE 2.2 TRIGGER TEST =====');

    -- Test 1: Missing date and status
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id,
        enrollment_date,
        status
    )
    VALUES (
        99991,
        1020,
        102,
        NULL,
        NULL
    );

    SELECT enrollment_date, status
    INTO v_date, v_status
    FROM enrollments
    WHERE enrollment_id = 99991;

    IF v_date IS NOT NULL AND v_status = 'Active' THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Missing date and status filled');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Missing values not filled');
    END IF;

    -- Test 2: Reject GPA below 3.0 for CS501
    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status
        )
        VALUES (
            99992,
            1034,
            110,
            SYSDATE,
            'Active'
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Low GPA accepted for CS501');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20109 THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Low GPA rejected for CS501');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                RAISE;
            END IF;
    END;

    ROLLBACK TO phase22_test;

    DBMS_OUTPUT.PUT_LINE('PASS: Test data rolled back');
    DBMS_OUTPUT.PUT_LINE('===== TEST COMPLETED =====');
END;
/


2.3  trg_enrollments_score. 


-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
--  Author  : Gisele Dushimimana | ID: 26710
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade
ON enrollments
FOR EACH ROW
BEGIN
    -- R6: Grade cannot be changed without changing the score.
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Grade cannot be changed directly. Update the score instead.'
        );
    END IF;

    -- R5: Validate, round and calculate the grade.
    IF INSERTING OR UPDATING('SCORE') THEN

        -- Reject scores outside the allowed range.
        IF :NEW.score IS NOT NULL THEN

            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score must be between 0 and 100.'
                );
            END IF;

            -- Round score to the nearest 0.5.
            :NEW.score := reg_util_pkg.round_score(:NEW.score);

            -- Automatically calculate the letter grade.
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

        ELSE
            -- A NULL score must have a NULL grade.
            :NEW.grade := NULL;
        END IF;

    END IF;
END;
/

Test:


UPDATE enrollments
SET score = 87.3
WHERE enrollment_id = 1;

SELECT enrollment_id, score, grade
FROM enrollments
WHERE enrollment_id = 1;

UPDATE enrollments
SET score = 105
WHERE enrollment_id = 1;

UPDATE enrollments
SET grade = 'A'
WHERE enrollment_id = 1;


2.4  trg_courses_protect. 



-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
--  Author  : Gisele Dushimimana | ID: 26710
-- ===========================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students
ON courses
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    -- R9: Prevent deleting a course that has enrollments.
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code ||
                ' cannot be deleted because it has enrollments.'
            );
        END IF;
    END IF;

    -- R9: Prevent reducing capacity below active enrollments.
    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
        AND status = 'Active';

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code ||
                ' has ' || v_count ||
                ' Active enrollments. Capacity cannot be lower.'
            );
        END IF;
    END IF;
END;
/

Test:

DELETE FROM courses
WHERE course_id = 101;

UPDATE courses
SET max_students = 2
WHERE course_id = 115;