
SET SERVEROUTPUT ON;

-- ===========================================
-- TRIGGER: trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Umutoni Hussina | ID: 28222
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Clean the names and email
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    -- Give a missing status the default value
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Validate the email address
    IF :NEW.email IS NULL
       OR INSTR(:NEW.email, '@') = 0
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email address'
        );
    END IF;

    -- Validate the student status
    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status'
        );
    END IF;
END;
/

-- ===========================================
-- TRIGGER: trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Umutoni Hussina | ID: 28222
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- Supply default enrollment date and status
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Look up the student's status and GPA.
    -- If the student does not exist, let the foreign key reject the row.
    BEGIN
        SELECT status, gpa
        INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = :NEW.student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_student_status := NULL;
            v_student_gpa := NULL;
    END;

    -- Only Active students may enroll
    IF v_student_status IS NOT NULL
       AND v_student_status <> 'Active'
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' is not Active'
        );
    END IF;

    -- Look up the course code.
    -- If the course does not exist, let the foreign key reject the row.
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_course_code := NULL;
    END;

    -- 500-level courses require a GPA of at least 3.0
    IF v_course_code IS NOT NULL
       AND REGEXP_LIKE(v_course_code, '5[0-9]{2}$')
       AND v_student_gpa IS NOT NULL
       AND v_student_gpa < 3.0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA is below 3.0 for course ' || v_course_code
        );
    END IF;
END;
/

-- ===========================================
-- TRIGGER: trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Umutoni Hussina | ID: 28222
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- A grade cannot be changed without changing the score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Change the score instead of changing the grade directly'
        );
    END IF;

    -- Validate and process a non-NULL score
    IF :NEW.score IS NOT NULL THEN

        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100'
            );
        END IF;

        -- Round the score to the nearest 0.5
        :NEW.score := reg_util_pkg.round_score(:NEW.score);

        -- Derive the grade from the rounded score
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

    ELSE
        -- A NULL score must have a NULL grade
        :NEW.grade := NULL;
    END IF;
END;
/

-- ===========================================
-- TRIGGER: trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Umutoni Hussina | ID: 28222
-- ===========================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
    v_active_count     NUMBER;
BEGIN
    -- Prevent deleting a course that has enrollments
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code || ' still has enrollments'
            );
        END IF;
    END IF;

    -- Prevent reducing capacity below active enrollments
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
                ' has ' || v_active_count || ' active enrollments'
            );
        END IF;
    END IF;
END;
/
