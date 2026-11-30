
-- =========================================================
-- Assignment 6 - Phase 2
-- File: 03_validation_triggers.sql
-- =========================================================


-- Remove the old combined trigger from the previous version.
-- This block is safe to run again.

BEGIN
    EXECUTE IMMEDIATE
        'DROP TRIGGER trg_enrollments_validate';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -4080 THEN
            RAISE;
        END IF;
END;
/

-- =========================================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- =========================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_position  NUMBER;
    v_dot_position NUMBER;
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    IF :NEW.first_name IS NULL
       OR :NEW.last_name IS NULL
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'First name and last name are required.'
        );
    END IF;

    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));

        v_at_position := INSTR(:NEW.email, '@');

        v_dot_position := INSTR(
            :NEW.email,
            '.',
            v_at_position + 1
        );

        IF v_at_position <= 1
           OR v_dot_position <= v_at_position + 1
           OR v_dot_position = LENGTH(:NEW.email)
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Invalid email address.'
            );
        END IF;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    IF :NEW.status NOT IN (
        'Active',
        'Inactive',
        'Suspended',
        'Graduated'
    ) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status.'
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_students_validate;


-- =========================================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- =========================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_course_level   VARCHAR2(10);
BEGIN
    -- R2: Set default enrollment date and status
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- R3 and R11: Check student status and GPA
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Only Active students may enroll.'
        );
    END IF;

    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    v_course_level := REGEXP_SUBSTR(
        v_course_code,
        '[0-9]+'
    );

    IF v_course_level IS NOT NULL
       AND SUBSTR(v_course_level, 1, 1) = '5'
    THEN
        IF v_student_gpa IS NULL
           OR v_student_gpa < 3.0
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'GPA must be at least 3.0 for 500-level courses.'
            );
        END IF;
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_enrollments_before_insert;


-- =========================================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF SCORE, GRADE
-- Rules   : R5, R6
-- =========================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade
ON enrollments
FOR EACH ROW
BEGIN
    -- R6: Grade cannot change independently of score
    IF UPDATING('GRADE')
       AND NOT UPDATING('SCORE')
       AND NVL(:NEW.grade, '##') <> NVL(:OLD.grade, '##')
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Grade cannot be changed independently of score.'
        );
    END IF;

    -- R5: A NULL score must have a NULL grade
    IF :NEW.score IS NULL THEN
        :NEW.grade := NULL;
    ELSE
        -- R5: Validate score range
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100.'
            );
        END IF;

        -- R5: Round score and derive grade
        :NEW.score := reg_util_pkg.round_score(
            :NEW.score
        );

        :NEW.grade := reg_util_pkg.letter_grade(
            :NEW.score
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_enrollments_score;


-- =========================================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF MAX_STUDENTS
-- Rules   : R9
-- =========================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students
ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
    v_active_count     NUMBER;
BEGIN
    -- R9: Do not delete a course that has enrollments
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code ||
                ' has enrollments and cannot be deleted.'
            );
        END IF;
    END IF;

    -- R9: Capacity cannot be lower than Active enrollments
    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_active_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code ||
                ' has ' || v_active_count ||
                ' Active enrollments.'
            );
        END IF;
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_courses_protect;


-- =========================================================
-- Check the Phase 2 triggers
-- =========================================================

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY trigger_name;

SELECT name, type, line, position, text
FROM user_errors
WHERE name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY name, sequence;
