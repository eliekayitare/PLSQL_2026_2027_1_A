
-- ============================================================
-- ASSIGNMENT 6 - PHASE 2
-- VALIDATION TRIGGERS
-- Student ID: 29820
-- Student: Arnold Gusenga
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- TRIGGER 1: STUDENT VALIDATION
-- Rule R1
-- ============================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Clean first name
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));

    -- Clean last name
    :NEW.last_name := INITCAP(TRIM(:NEW.last_name));

    -- Convert email to lowercase
    :NEW.email := LOWER(TRIM(:NEW.email));

    -- Validate required names and email
    IF :NEW.first_name IS NULL
       OR :NEW.last_name IS NULL
       OR :NEW.email IS NULL
       OR INSTR(:NEW.email, '@') = 0
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'First name, last name, and a valid email are required'
        );
    END IF;

    -- Validate student status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    ELSIF :NEW.status NOT IN (
        'Active',
        'Inactive',
        'Suspended',
        'Graduated'
    ) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status'
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_students_validate;


-- ============================================================
-- TRIGGER 2: ENROLLMENT DEFAULTS AND STUDENT STATUS
-- Rules R2, R3 and R11
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- Default enrollment date
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    -- Default enrollment status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Get the student's status and GPA
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    -- Only active students can enroll
    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id || ' is not Active'
        );
    END IF;

    -- Check whether a 500-level course requires GPA >= 3.0
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    IF REGEXP_LIKE(v_course_code, '5[0-9][0-9]$')
       AND NVL(v_student_gpa, 0) < 3.0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA must be at least 3.0 for course ' || v_course_code
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_enrollments_before_insert;


-- ============================================================
-- TRIGGER 3: SCORE AND GRADE VALIDATION
-- Rules R5 and R6
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- A grade cannot be changed without changing the score
    IF UPDATING('GRADE')
       AND NOT UPDATING('SCORE')
       AND NVL(:NEW.grade, '##NULL##') <>
           NVL(:OLD.grade, '##NULL##')
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Update the score instead of changing the grade directly'
        );
    END IF;

    -- Validate and round a non-null score
    IF :NEW.score IS NOT NULL THEN

        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100'
            );
        END IF;

        :NEW.score := reg_util_pkg.round_score(:NEW.score);

        -- Derive grade from the rounded score
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

    ELSE
        -- No score means no grade
        :NEW.grade := NULL;
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_enrollments_score;


-- ============================================================
-- TRIGGER 4: COURSE PROTECTION
-- Rules R9
-- ============================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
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
                'Course ID ' || :OLD.course_id || ' has enrollments'
            );
        END IF;

    -- Prevent reducing capacity below active enrollments
    ELSIF UPDATING('MAX_STUDENTS') THEN

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_enrollment_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Active enrollments: ' || v_enrollment_count ||
                ', requested capacity: ' || :NEW.max_students
            );
        END IF;

    END IF;
END;
/

SHOW ERRORS TRIGGER trg_courses_protect;


-- ============================================================
-- PHASE 2: CHECK TRIGGER STATUS
-- ============================================================

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY trigger_name;
