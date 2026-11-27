-- ===========================================
-- TRIGGER : trg_students_validate
-- Table : Students
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE OF first_name, last_name, etc
-- Rules : R1
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN

    -- Clean first name
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));

    -- Clean last name
    :NEW.last_name := INITCAP(TRIM(:NEW.last_name));

    -- Clean email
    :NEW.email := LOWER(TRIM(:NEW.email));

    -- Default missing status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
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
    IF UPPER(TRIM(:NEW.status)) NOT IN ('ACTIVE', 'INACTIVE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status'
        );
    END IF;

    -- Normalize status
    :NEW.status := INITCAP(TRIM(:NEW.status));

END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table : Enrollments
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OF Enrollments
-- Rules : R2, R3, R11
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN

    -- R2: Default enrollment date
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    -- R2: Default enrollment status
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

    -- R3: Student must be Active
    IF UPPER(v_student_status) <> 'ACTIVE' THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id || ' is not Active'
        );

    END IF;

    -- R11: GPA requirement for 500-level courses
    IF REGEXP_LIKE(v_course_code, '(^|[^0-9])5[0-9]{2}([^0-9]|$)')
       AND v_student_gpa < 3.0 THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA is ' || v_student_gpa ||
            '; minimum GPA for ' || v_course_code || ' is 3.0'
        );

    END IF;

END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table : Enrollments
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE OF SCORE, gpa, ENROLLMENTS
-- Rules : R5, R6
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN

    -- Reject grade changes without score changes
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Grade cannot be changed without changing the score'
        );

    END IF;

    -- Validate score when provided
    IF :NEW.score IS NOT NULL THEN

        -- Reject scores outside the permitted range
        IF :NEW.score < 0 OR :NEW.score > 100 THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100'
            );

        END IF;

        -- R5: Round score
        :NEW.score := reg_util_pkg.round_score(:NEW.score);

        -- R6: Calculate correct grade
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

    ELSE
        :NEW.grade := NULL;

    END IF;

END;
/


-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table : Coourses
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE OF max_students
-- Rules : R5, R6
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
BEGIN

    -- Handle course deletion
    IF DELETING THEN

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Cannot delete course ' || :OLD.course_code ||
                ' because it has ' || v_enrollment_count ||
                ' enrollment(s)'
            );

        END IF;

    END IF;

    -- Handle maximum capacity updates
    IF UPDATING('MAX_STUDENTS') THEN

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND UPPER(status) = 'ACTIVE';

        IF :NEW.max_students < v_enrollment_count THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code ||
                ' has ' || v_enrollment_count ||
                ' Active enrollments; new capacity is ' ||
                :NEW.max_students
            );

        END IF;

    END IF;

END;
/