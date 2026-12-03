--------------------------------------------------------------------------------
-- Script: 03_validation_triggers.sql
-- Purpose: BEFORE row-level validation triggers on STUDENTS, ENROLLMENTS,
--          and COURSES (R1-R3, R5, R6, R9, R11)
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

-- TRIGGER: trg_students_validate
-- Table  : STUDENTS
-- Timing : BEFORE   Level: ROW
-- Events : INSERT OR UPDATE
-- Rules  : R1

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_pos  NUMBER;
    v_dot_pos NUMBER;
BEGIN
    IF :NEW.first_name IS NOT NULL THEN
        :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    END IF;

    IF :NEW.last_name IS NOT NULL THEN
        :NEW.last_name := INITCAP(TRIM(:NEW.last_name));
    END IF;

    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    IF :NEW.first_name IS NULL OR :NEW.last_name IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'First and last name are required'
        );
    END IF;

    IF :NEW.email IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email is required'
        );
    END IF;

    v_at_pos  := INSTR(:NEW.email, '@');
    v_dot_pos := INSTR(:NEW.email, '.', v_at_pos + 1);

    IF v_at_pos = 0 OR v_dot_pos = 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email format: ' || :NEW.email
        );
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;
END;
/

-- TRIGGER: trg_enrollments_before_insert
-- Table  : ENROLLMENTS
-- Timing : BEFORE   Level: ROW
-- Events : INSERT
-- Rules  : R2, R3, R11

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_num_part    VARCHAR2(20);
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = :NEW.student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN; -- Let foreign key handle missing student
    END;

    IF v_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' has status ' || v_status
        );
    END IF;

    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN; -- Let foreign key handle missing course
    END;

    v_num_part := REGEXP_SUBSTR(v_course_code, '[0-9]+');
    IF v_num_part IS NOT NULL AND SUBSTR(v_num_part, 1, 1) = '5' THEN
        IF NVL(v_gpa, 0) < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Student ' || :NEW.student_id || ' GPA ' || NVL(TO_CHAR(v_gpa), '0')
                || ' < 3.0 for ' || v_course_code
            );
        END IF;
    END IF;
END;
/

-- TRIGGER: trg_enrollments_score
-- Table  : ENROLLMENTS
-- Timing : BEFORE   Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules  : R5, R6

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        IF NVL(:NEW.grade, '~') <> NVL(:OLD.grade, '~') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Enrollment ' || :NEW.enrollment_id
            );
        END IF;
    END IF;

    IF INSERTING OR UPDATING('SCORE') THEN
        IF :NEW.score IS NOT NULL THEN
            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score ' || :NEW.score || ' outside 0..100'
                );
            END IF;

            :NEW.score := reg_util_pkg.round_score(:NEW.score);
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
        ELSE
            :NEW.grade := NULL;
        END IF;
    END IF;
END;
/

-- TRIGGER: trg_courses_protect
-- Table  : COURSES
-- Timing : BEFORE   Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules  : R9

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total_enr  NUMBER;
    v_active_enr NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_total_enr
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_total_enr > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code || ' has ' || v_total_enr || ' enrollment(s)'
            );
        END IF;
    END IF;

    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
        INTO v_active_enr
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_active_enr THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'New max_students ' || :NEW.max_students
                || ' < Active enrollments ' || v_active_enr
            );
        END IF;
    END IF;
END;
/