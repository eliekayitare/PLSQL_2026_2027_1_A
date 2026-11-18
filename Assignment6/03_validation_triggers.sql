
-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Format student names
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name := INITCAP(TRIM(:NEW.last_name));

    -- Convert email to lowercase
    :NEW.email := LOWER(TRIM(:NEW.email));

    -- Validate email
    IF :NEW.email IS NULL
       OR INSTR(:NEW.email, '@') <= 1
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email address'
        );
    END IF;

    -- Set default student status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    ELSIF :NEW.status NOT IN (
        'Active', 'Inactive', 'Suspended', 'Graduated'
    ) THEN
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
-- Rules   : R2, R3, R10, R11
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
BEGIN
    -- Check maintenance mode
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode
        );
    END IF;

    -- Set default enrollment date and status
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Get student and course information
    SELECT s.status, s.gpa, c.course_code
    INTO v_student_status, v_student_gpa, v_course_code
    FROM students s
    JOIN courses c ON c.course_id = :NEW.course_id
    WHERE s.student_id = :NEW.student_id;

    -- R3: Only Active students can enrol
    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active
        );
    END IF;

    -- R11: GPA requirement for 500-level courses
    IF REGEXP_LIKE(v_course_code, '5[0-9]{2}')
       AND NVL(v_student_gpa, 0) < 3.0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low
        );
    END IF;
END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R5, R6
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE ON enrollments
FOR EACH ROW
BEGIN
    -- R5: Validate score
    IF :NEW.score IS NOT NULL THEN
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100'
            );
        END IF;

        -- Round score to nearest 0.5
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
    END IF;

    -- R6: Prevent independent grade changes
    IF UPDATING AND :NEW.grade <> :OLD.grade THEN
        IF :NEW.score = :OLD.score THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change
            );
        END IF;
    END IF;

    -- Derive grade from score
    IF :NEW.score IS NULL THEN
        :NEW.grade := NULL;
    ELSE
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    END IF;
END;
/



-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : UPDATE OR DELETE
-- Rules   : R9
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE UPDATE OR DELETE ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
BEGIN
    -- R9: Prevent deleting a course with enrollments
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use
            );
        END IF;
    END IF;

    -- R9: Prevent capacity below active enrollments
    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_enrollment_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low
            );
        END IF;
    END IF;
END;
/
