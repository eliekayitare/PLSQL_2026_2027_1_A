-- =========================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- File: 03_validation_triggers.sql 
-- Purpose: Centralized trigger error handling and maintenance mode
-- Student: Alaa Faheem Saeed Balhusn
-- Student ID: 28530
-- =========================================================

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Alaa Balhusn | ID: 28530
-- Part    : 2.1
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW

DECLARE
    v_at_position NUMBER;
BEGIN

    -- Clean student names
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- Clean email
    :NEW.email := LOWER(TRIM(:NEW.email));

    -- Default status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    -- Validate email
    v_at_position := INSTR(:NEW.email, '@');

    IF :NEW.email IS NULL
       OR v_at_position = 0
       OR INSTR(:NEW.email, '.', v_at_position + 1) = 0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email address'
        );
    END IF;

    -- Validate status
    IF :NEW.status NOT IN
       ('Active', 'Inactive', 'Suspended', 'Graduated')
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status'
        );
    END IF;

END;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Alaa Balhusn | ID: 28530
-- Part    :2.2
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW

DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;

BEGIN

    -- Apply default values
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Retrieve student information
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    -- Retrieve course code
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    -- R3: Only Active students may enroll
    IF v_student_status <> 'Active' THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id || ' is not Active'
        );

    END IF;

    -- R11: 500-level courses require GPA >= 3.0
    IF REGEXP_LIKE(v_course_code, '[0-9]{3}$')
       AND TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+$'))
           BETWEEN 500 AND 599
       AND (v_student_gpa IS NULL OR v_student_gpa < 3.0)
    THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA is below 3.0 for course ' || v_course_code
        );

    END IF;

END;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Alaa Balhusn | ID: 28530
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW

BEGIN
    -- R6: Grade cannot change independently
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Grade can only be changed by changing the score'
        );

    END IF;

    -- R5: Process new enrollments and score updates
    IF INSERTING OR UPDATING('SCORE') THEN

        IF :NEW.score IS NOT NULL THEN

            IF :NEW.score < 0 OR :NEW.score > 100 THEN

                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score must be between 0 and 100'
                );

            END IF;

            :NEW.score := reg_util_pkg.round_score(:NEW.score);

        END IF;

        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

    END IF;

END;
/
-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF MAX_STUDENTS
-- Rules   : R9
-- Author  : Alaa Balhusn | ID: 28530
-- Part    : 2.4
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW

DECLARE
    v_count NUMBER;

BEGIN

    -- R9: Prevent deleting a course with enrollments
    IF DELETING THEN

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_count > 0 THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ID ' || :OLD.course_id ||
                ' still has enrollments'
            );

        END IF;

    -- R9: Protect course capacity
    ELSIF UPDATING('MAX_STUDENTS') THEN

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
        AND status = 'Active';

        IF :NEW.max_students < v_count THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ID ' || :OLD.course_id ||
                ' has ' || v_count || ' active enrollments'
            );

        END IF;

    END IF;

END;
/

--=====================================
-- Compile and verify all four triggers
--=====================================
SELECT
    trigger_name,
    status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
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
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY name, sequence;

--================================================
-- Phase 2 Testing
--================================================

SET SERVEROUTPUT ON;

SAVEPOINT phase2_test_start;

DECLARE
    v_student_id       NUMBER;
    v_inactive_id      NUMBER;
    v_low_gpa_id       NUMBER;
    v_course_id        NUMBER;
    v_course_500_id    NUMBER;
    v_test_enrollment  NUMBER;
    v_count            NUMBER;
    v_first_name       VARCHAR2(50);
    v_last_name        VARCHAR2(50);
    v_email            VARCHAR2(100);
    v_status           VARCHAR2(20);
    v_score            NUMBER;
    v_grade            VARCHAR2(2);
    v_date             DATE;

BEGIN

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('       PHASE 2 - TRIGGER TESTS');
    DBMS_OUTPUT.PUT_LINE('========================================');


    ------------------------------------------------
    -- TEST 1: R1 - STUDENT FORMATTING
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 1: STUDENT FORMATTING (R1)');

    SELECT MIN(student_id)
    INTO v_student_id
    FROM students;

    UPDATE students
    SET first_name = '  aLaA  ',
        last_name = '  bALhUSN  ',
        email = 'ALAA.TEST@EXAMPLE.COM',
        status = NULL
    WHERE student_id = v_student_id;

    SELECT first_name, last_name, email, status
    INTO v_first_name, v_last_name, v_email, v_status
    FROM students
    WHERE student_id = v_student_id;

    IF v_first_name = 'Alaa'
       AND v_last_name = 'Balhusn'
       AND v_email = 'alaa.test@example.com'
       AND v_status = 'Active'
    THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Student formatting and default status');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Student formatting');
    END IF;


    -- Invalid email
    BEGIN
        UPDATE students
        SET email = 'invalidemail'
        WHERE student_id = v_student_id;

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid email accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid email rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
            END IF;
    END;


    -- Invalid status
    BEGIN
        UPDATE students
        SET status = 'Unknown'
        WHERE student_id = v_student_id;

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid status accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid status rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
            END IF;
    END;


    ------------------------------------------------
    -- TEST 2: R2, R5, R6 - VALID ENROLLMENT
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 2: ENROLLMENT DEFAULTS (R2)');

    BEGIN

        SELECT s.student_id, c.course_id
        INTO v_student_id, v_course_id
        FROM students s
        CROSS JOIN courses c
        WHERE s.status = 'Active'
          AND s.gpa >= 3.0
          AND c.course_code IS NOT NULL
          AND NOT REGEXP_LIKE(c.course_code, '[5][0-9]{2}$')
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.course_id = c.course_id
          )
          AND ROWNUM = 1;

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_test_enrollment
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status,
            score,
            grade
        )
        VALUES (
            v_test_enrollment,
            v_student_id,
            v_course_id,
            NULL,
            NULL,
            87.3,
            NULL
        );

        SELECT enrollment_date, status, score, grade
        INTO v_date, v_status, v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = v_test_enrollment;

        IF v_date IS NOT NULL AND TRUNC(v_date) = TRUNC(SYSDATE)
           AND v_status = 'Active'
        THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Default enrollment date and status');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment defaults');
        END IF;


        ------------------------------------------------
        -- TEST 3: R5 - SCORE ROUNDING AND LETTER GRADE
        ------------------------------------------------

        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 3: SCORE VALIDATION (R5)');

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Score rounded to 87.5');
            DBMS_OUTPUT.PUT_LINE('PASS: Correct letter grade B');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: Score or letter grade incorrect');
        END IF;


        -- Invalid score
        BEGIN

            UPDATE enrollments
            SET score = 105
            WHERE enrollment_id = v_test_enrollment;

            DBMS_OUTPUT.PUT_LINE('FAIL: Invalid score accepted');

        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                    DBMS_OUTPUT.PUT_LINE('PASS: Score above 100 rejected');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;


        ------------------------------------------------
        -- TEST 4: R6 - INDEPENDENT GRADE CHANGE
        ------------------------------------------------

        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 4: GRADE PROTECTION (R6)');

        BEGIN

            UPDATE enrollments
            SET grade = 'A'
            WHERE enrollment_id = v_test_enrollment;

            DBMS_OUTPUT.PUT_LINE('FAIL: Independent grade change accepted');

        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                    DBMS_OUTPUT.PUT_LINE('PASS: Independent grade change rejected');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;


    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'SKIP: No suitable Active student/course pair available'
            );
    END;


    ------------------------------------------------
    -- TEST 5: R3 - INACTIVE STUDENT
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 5: STUDENT ENROLLMENT RESTRICTION (R3)');

    BEGIN

        SELECT MIN(student_id)
        INTO v_inactive_id
        FROM students
        WHERE status IN ('Inactive', 'Suspended', 'Graduated');

        IF v_inactive_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('SKIP: No inactive student available');
        ELSE

            SELECT MIN(course_id)
            INTO v_course_id
            FROM courses;

            SELECT NVL(MAX(enrollment_id), 0) + 1
            INTO v_test_enrollment
            FROM enrollments;

            INSERT INTO enrollments (
                enrollment_id, student_id, course_id, status
            )
            VALUES (
                v_test_enrollment,
                v_inactive_id,
                v_course_id,
                NULL
            );

            DBMS_OUTPUT.PUT_LINE('FAIL: Inactive student was enrolled');

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Inactive student rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
            END IF;
    END;


    ------------------------------------------------
    -- TEST 6: R11 - 500-LEVEL COURSE GPA
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 6: 500-LEVEL GPA REQUIREMENT (R11)');

    BEGIN

        SELECT MIN(student_id)
        INTO v_low_gpa_id
        FROM students
        WHERE status = 'Active'
          AND (gpa < 3.0 OR gpa IS NULL);

        SELECT MIN(course_id)
        INTO v_course_500_id
        FROM courses
        WHERE REGEXP_LIKE(course_code, '[5][0-9]{2}$');

        IF v_low_gpa_id IS NULL OR v_course_500_id IS NULL THEN

            DBMS_OUTPUT.PUT_LINE(
                'SKIP: No suitable low-GPA student or 500-level course'
            );

        ELSE

            SELECT NVL(MAX(enrollment_id), 0) + 1
            INTO v_test_enrollment
            FROM enrollments;

            INSERT INTO enrollments (
                enrollment_id, student_id, course_id, status
            )
            VALUES (
                v_test_enrollment,
                v_low_gpa_id,
                v_course_500_id,
                'Active'
            );

            DBMS_OUTPUT.PUT_LINE('FAIL: Low-GPA student enrolled');

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Low GPA rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
            END IF;
    END;


    ------------------------------------------------
    -- TEST 7: R9 - COURSE DELETION PROTECTION
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 7: COURSE DELETION PROTECTION (R9)');

    BEGIN

        SELECT MIN(c.course_id)
        INTO v_course_id
        FROM courses c
        WHERE EXISTS (
            SELECT 1
            FROM enrollments e
            WHERE e.course_id = c.course_id
        );

        IF v_course_id IS NULL THEN

            DBMS_OUTPUT.PUT_LINE('SKIP: No course with enrollments');

        ELSE

            DELETE FROM courses
            WHERE course_id = v_course_id;

            DBMS_OUTPUT.PUT_LINE('FAIL: Course with enrollments deleted');

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Course deletion rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
            END IF;
    END;


    ------------------------------------------------
    -- TEST 8: R9 - COURSE CAPACITY PROTECTION
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 8: COURSE CAPACITY PROTECTION (R9)');

    BEGIN

        SELECT course_id, COUNT(*)
        INTO v_course_id, v_count
        FROM enrollments
        WHERE status = 'Active'
        GROUP BY course_id
        HAVING COUNT(*) > 0
        AND ROWNUM = 1;

        UPDATE courses
        SET max_students = v_count - 1
        WHERE course_id = v_course_id;

        DBMS_OUTPUT.PUT_LINE('FAIL: Capacity below active enrollments accepted');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('SKIP: No active enrollments found');

        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Capacity reduction rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
            END IF;
    END;


    ------------------------------------------------
    -- FINISH
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========================================');
    DBMS_OUTPUT.PUT_LINE('       PHASE 2 TESTING COMPLETED');
    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/

ROLLBACK TO phase2_test_start;


--===========================================
SET SERVEROUTPUT ON;

SAVEPOINT phase2_remaining_tests;

DECLARE
    v_student_id NUMBER;
    v_course_id NUMBER;
    v_enrollment_id NUMBER;
    v_count NUMBER;

BEGIN

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 2 - REMAINING TESTS');
    DBMS_OUTPUT.PUT_LINE('================================');

    ------------------------------------------------
    -- TEST 1: R3 - INACTIVE STUDENT
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 1: R3');

    BEGIN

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

        UPDATE students
        SET status = 'Inactive'
        WHERE student_id = v_student_id;

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_enrollment_id
        FROM enrollments;

        BEGIN

            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id,
                status
            )
            VALUES (
                v_enrollment_id,
                v_student_id,
                v_course_id,
                'Active'
            );

            DBMS_OUTPUT.PUT_LINE('FAIL: Inactive student accepted');

        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                    DBMS_OUTPUT.PUT_LINE('PASS: Inactive student rejected');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;

        END;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('SKIP: No suitable student/course pair');

    END;


    ------------------------------------------------
    -- TEST 2: R9 - COURSE CAPACITY
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 2: R9');

    BEGIN

        SELECT course_id, active_count
        INTO v_course_id, v_count
        FROM (
            SELECT course_id, COUNT(*) AS active_count
            FROM enrollments
            WHERE status = 'Active'
            GROUP BY course_id
            HAVING COUNT(*) > 0
            ORDER BY COUNT(*) DESC
        )
        WHERE ROWNUM = 1;

        UPDATE courses
        SET max_students = v_count - 1
        WHERE course_id = v_course_id;

        DBMS_OUTPUT.PUT_LINE('FAIL: Capacity reduction accepted');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('SKIP: No active enrollments');

        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Capacity reduction rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
            END IF;

    END;


    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'REMAINING TESTS COMPLETED');

END;
/

ROLLBACK TO phase2_remaining_tests;


--=================================================
--END OF PHASE 2
--=================================================