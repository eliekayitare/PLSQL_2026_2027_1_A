--Phase 2: Row-Level Validation Triggers, BEFORE
-- =====================================================
-- TRIGGER: trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Eric Kayihura ID:29719
-- ======================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN

    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));

    :NEW.last_name := INITCAP(TRIM(:NEW.last_name));

    :NEW.email := LOWER(TRIM(:NEW.email));

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := TRIM(:NEW.status);
    END IF;

    IF :NEW.email IS NULL
       OR INSTR(:NEW.email, '@') = 0
       OR INSTR(
            :NEW.email,
            '.',
            INSTR(:NEW.email, '@') + 1
          ) = 0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email address'
        );
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated')
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;

END;
/
-- Testing the triggers
INSERT INTO students ( student_id, first_name, last_name, email)
    VALUES ( 9001, '   kane ', ' LOE', 'kane.Loe@Email.com');

SELECT student_id, first_name, last_name, email, status
FROM students WHERE student_id = 9001;

INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (9002, 'Peter', 'Smith', 'peter.smith-at-email');
    

-- ===========================================
-- TRIGGER: trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Eric Kayihura | ID: 29719
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- R2: Supply default enrollment date and status
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Retrieve the student's status and GPA
    BEGIN
        SELECT status, gpa
        INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = :NEW.student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Student ID does not exist: ' || :NEW.student_id
            );
    END;

    -- R3: Only Active students may enroll
    IF v_student_status <> 'Active' OR v_student_status IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id ||
            ' is not Active'
        );
    END IF;

    -- Retrieve the course code
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    -- R11: 500-level courses require GPA >= 3.0
    IF REGEXP_LIKE(UPPER(v_course_code), '^[A-Z]+5[0-9]{2}$')
       AND NVL(v_student_gpa, 0) < 3.0 THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student ' || :NEW.student_id ||
            ' needs GPA >= 3.0 for course ' || v_course_code
        );
    END IF;
END;
/
--Test R2
INSERT INTO enrollments ( enrollment_id, student_id, course_id)
VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments),1002,102);

SELECT enrollment_id, student_id, course_id, enrollment_date,status
FROM enrollments WHERE student_id = 1002 AND course_id = 102;
--Test R3
INSERT INTO enrollments ( enrollment_id, student_id, course_id)
VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments),1049,101);

--Test R11
INSERT INTO enrollments (enrollment_id, student_id, course_id)
VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments),1016,110);


-- ===========================================
-- TRIGGER: trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Eric Kayihura | ID: 29719
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade
ON enrollments
FOR EACH ROW
BEGIN
    -- R6: Prevent direct grade changes
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        IF NVL(:NEW.grade, 'X') <> NVL(:OLD.grade, 'X') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Grade cannot be changed directly. Update the score instead.'
            );
        END IF;
    END IF;

    -- R5: Validate and process score
    IF INSERTING OR UPDATING('SCORE') THEN

        IF :NEW.score IS NOT NULL THEN

            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score must be between 0 and 100.'
                );
            END IF;

            -- Round score to nearest 0.5
            :NEW.score := reg_util_pkg.round_score(:NEW.score);

            -- Calculate grade automatically
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

        ELSE
            :NEW.grade := NULL;
        END IF;

    END IF;
END;
/

--Test R5
UPDATE enrollments
SET score = 105
WHERE enrollment_id = 1;

--Test R6
UPDATE enrollments
SET grade = CASE
              WHEN grade = 'A' THEN 'F'
              ELSE 'A'
            END
WHERE enrollment_id = 1;


-- ===========================================
-- TRIGGER: trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Eric Kayihura | ID: 29719
-- ===========================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students
ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
BEGIN
    -- R9: A course with enrollments cannot be deleted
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

    -- R9: Capacity cannot be below active enrollment count
    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_enrollment_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code ||
                ' has ' || v_enrollment_count ||
                ' active enrollments. Capacity cannot be lower.'
            );
        END IF;
    END IF;
END;
/

--Test R9
DELETE FROM courses
    WHERE course_id = 101;

UPDATE courses
SET max_students = 4
WHERE course_id = 101;

    