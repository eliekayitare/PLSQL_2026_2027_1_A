
-- =========================================================
-- Assignment 6: Guarding the Registrar Data
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- Group: A
-- File: 03_validation_triggers.sql
-- =========================================================


-- =========================================================
-- Trigger: TRG_STUDENTS_VALIDATE
-- Table: STUDENTS
-- Timing: BEFORE
-- Level: ROW
-- Events: INSERT OR UPDATE
-- Rules: R1 - Validate and standardize student data
-- Author: Desiree Monconjay Jacobs (25902)
-- =========================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- R1: Names are required and standardized
    IF TRIM(:NEW.first_name) IS NULL
       OR TRIM(:NEW.last_name) IS NULL THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Student first name and last name are required.'
        );
    END IF;

    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- R1: Email is required and standardized
    IF TRIM(:NEW.email) IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Student email is required.'
        );
    END IF;

    :NEW.email := LOWER(TRIM(:NEW.email));

    -- R1: Email must contain @ and a period after @
    IF INSTR(:NEW.email, '@') = 0
       OR INSTR(
            :NEW.email,
            '.',
            INSTR(:NEW.email, '@') + 1
          ) = 0 THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email format.'
        );
    END IF;

    -- R1: Default missing status to Active
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    -- R1: Only the four permitted statuses are accepted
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


-- =========================================================
-- Trigger: TRG_ENROLLMENTS_BEFORE_INSERT
-- Table: ENROLLMENTS
-- Timing: BEFORE
-- Level: ROW
-- Events: INSERT
-- Rules: R2, R3, R11 - Defaults, student status and GPA
-- Author: Desiree Monconjay Jacobs (25902)
-- =========================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- R2: Default enrollment date and status
    :NEW.enrollment_date :=
        NVL(:NEW.enrollment_date, SYSDATE);

    :NEW.status :=
        NVL(:NEW.status, 'Active');

    -- Retrieve the student's status and GPA
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    -- R3: Only Active students may enroll
    IF UPPER(TRIM(v_student_status)) <> 'ACTIVE' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Only Active students may enroll in courses.'
        );
    END IF;

    -- Retrieve the course code
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    -- R11: 500-level courses require GPA >= 3.00
    IF SUBSTR(v_course_code, -3, 1) = '5'
       AND NVL(v_student_gpa, 0) < 3.00 THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'A minimum GPA of 3.00 is required for 500-level courses.'
        );
    END IF;
END;
/


-- =========================================================
-- Trigger: TRG_ENROLLMENTS_SCORE
-- Table: ENROLLMENTS
-- Timing: BEFORE
-- Level: ROW
-- Events: INSERT OR UPDATE OF SCORE, GRADE
-- Rules: R5, R6 - Validate score and derive grade
-- Author: Desiree Monconjay Jacobs (25902)
-- =========================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R5: Score must be between 0 and 100
    IF :NEW.score IS NOT NULL
       AND (:NEW.score < 0 OR :NEW.score > 100) THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score,
            'Score must be between 0 and 100.'
        );
    END IF;

    -- R6: Grade cannot change independently of score
    IF UPDATING('GRADE')
       AND NOT UPDATING('SCORE')
       AND NVL(:NEW.grade, 'NULL') <>
           NVL(:OLD.grade, 'NULL') THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Grade cannot be changed without updating the score.'
        );
    END IF;

    -- R5: Round score and derive letter grade
    IF :NEW.score IS NOT NULL THEN
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

    ELSIF INSERTING THEN
        :NEW.grade := NULL;
    END IF;
END;
/


-- =========================================================
-- Trigger: TRG_COURSES_PROTECT
-- Table: COURSES
-- Timing: BEFORE
-- Level: ROW
-- Events: DELETE OR UPDATE OF MAX_STUDENTS
-- Rules: R9 - Protect courses and enrollment capacity
-- Author: Desiree Monconjay Jacobs (25902)
-- =========================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
    v_active_count     NUMBER;
BEGIN
    -- R9: A course with any enrollment cannot be deleted
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Cannot delete a course that has enrollments.'
            );
        END IF;
    END IF;

    -- R9: Capacity cannot be lower than active enrollments
    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND UPPER(status) = 'ACTIVE';

        IF :NEW.max_students < v_active_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course capacity cannot be lower than its active enrollment count.'
            );
        END IF;
    END IF;
END;
/
