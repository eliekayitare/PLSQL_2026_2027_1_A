
-- =====================================================
-- AUCA - INSY 8311
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- PHASE 2: ROW-LEVEL VALIDATION TRIGGERS
-- Author: MUTWARE Shammah
-- Student ID: 20253SEN015
-- =====================================================


-- 2.1 TRIGGER: STUDENT VALIDATION
-- Table: STUDENTS
-- Timing: BEFORE
-- Level: ROW
-- Events: INSERT OR UPDATE
-- Rules: R1

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON STUDENTS
FOR EACH ROW
BEGIN
    -- Clean student names
    :NEW.FIRST_NAME := INITCAP(TRIM(:NEW.FIRST_NAME));
    :NEW.LAST_NAME  := INITCAP(TRIM(:NEW.LAST_NAME));

    -- Convert email to lowercase
    :NEW.EMAIL := LOWER(TRIM(:NEW.EMAIL));

    -- Set default status
    IF :NEW.STATUS IS NULL THEN
        :NEW.STATUS := 'Active';
    ELSE
        :NEW.STATUS := TRIM(:NEW.STATUS);
    END IF;

    -- Validate email
    IF :NEW.EMAIL IS NULL
       OR INSTR(:NEW.EMAIL, '@') = 0
       OR INSTR(
            :NEW.EMAIL,
            '.',
            INSTR(:NEW.EMAIL, '@') + 1
          ) = 0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email address'
        );
    END IF;

    -- Validate student status
    IF :NEW.STATUS NOT IN
       ('Active', 'Inactive', 'Suspended', 'Graduated')
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status'
        );
    END IF;
END;
/


-- =====================================================
-- 2.2 TRIGGER: ENROLLMENT BEFORE INSERT
-- Table: ENROLLMENTS
-- Timing: BEFORE
-- Level: ROW
-- Events: INSERT
-- Rules: R2, R3, R11
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON ENROLLMENTS
FOR EACH ROW
DECLARE
    v_student_status STUDENTS.STATUS%TYPE;
    v_student_gpa    STUDENTS.GPA%TYPE;
    v_course_code    COURSES.COURSE_CODE%TYPE;
    v_course_level   NUMBER;
BEGIN
    -- Set default enrollment date
    IF :NEW.ENROLLMENT_DATE IS NULL THEN
        :NEW.ENROLLMENT_DATE := SYSDATE;
    END IF;

    -- Set default enrollment status
    IF :NEW.STATUS IS NULL THEN
        :NEW.STATUS := 'Active';
    END IF;

    -- Get student and course information
    SELECT s.STATUS, s.GPA, c.COURSE_CODE
    INTO v_student_status, v_student_gpa, v_course_code
    FROM STUDENTS s
    JOIN COURSES c
      ON c.COURSE_ID = :NEW.COURSE_ID
    WHERE s.STUDENT_ID = :NEW.STUDENT_ID;

    -- Rule R3: Student must be active
    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID: ' || :NEW.STUDENT_ID
        );
    END IF;

    -- Identify the numerical course level
    v_course_level :=
        TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));

    -- Rule R11: 500-level courses require GPA >= 3.0
    IF v_course_level >= 500
       AND NVL(v_student_gpa, 0) < 3.0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA: ' || v_student_gpa ||
            ', Course: ' || v_course_code
        );
    END IF;
END;
/


-- =====================================================
-- 2.3 TRIGGER: ENROLLMENT SCORE VALIDATION
-- Table: ENROLLMENTS
-- Timing: BEFORE
-- Level: ROW
-- Events: INSERT OR UPDATE OF SCORE, GRADE
-- Rules: R5, R6
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF SCORE, GRADE ON ENROLLMENTS
FOR EACH ROW
BEGIN
    -- Rule R6: Grade cannot change without score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Change the score instead of changing the grade'
        );
    END IF;

    -- Rule R5: Validate score range
    IF :NEW.SCORE IS NOT NULL THEN

        IF :NEW.SCORE < 0 OR :NEW.SCORE > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100'
            );
        END IF;

        -- Round score to nearest 0.5
        :NEW.SCORE := reg_util_pkg.round_score(:NEW.SCORE);

        -- Derive grade from rounded score
        :NEW.GRADE := reg_util_pkg.letter_grade(:NEW.SCORE);

    ELSE
        -- Grade must be NULL when score is NULL
        :NEW.GRADE := NULL;
    END IF;
END;
/


-- =====================================================
-- 2.4 TRIGGER: COURSE PROTECTION
-- Table: COURSES
-- Timing: BEFORE
-- Level: ROW
-- Events: DELETE OR UPDATE OF MAX_STUDENTS
-- Rules: R9
-- =====================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF MAX_STUDENTS ON COURSES
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
BEGIN
    -- Handle course deletion
    IF DELETING THEN

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM ENROLLMENTS
        WHERE COURSE_ID = :OLD.COURSE_ID;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ID: ' || :OLD.COURSE_ID
            );
        END IF;

    -- Handle course capacity update
    ELSIF UPDATING('MAX_STUDENTS') THEN

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM ENROLLMENTS
        WHERE COURSE_ID = :OLD.COURSE_ID
          AND STATUS = 'Active';

        IF :NEW.MAX_STUDENTS < v_enrollment_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Active enrollments: ' || v_enrollment_count
            );
        END IF;

    END IF;
END;
/

-- =====================================================
-- PHASE 2: VERIFY TRIGGERS
-- =====================================================

SELECT
    TRIGGER_NAME,
    STATUS,
    TRIGGER_TYPE,
    TRIGGERING_EVENT
FROM USER_TRIGGERS
WHERE TRIGGER_NAME IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY TRIGGER_NAME;

-- CHECK FOR COMPILATION ERRORS

SELECT
    NAME,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE TYPE = 'TRIGGER'
AND NAME IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY NAME, SEQUENCE;
