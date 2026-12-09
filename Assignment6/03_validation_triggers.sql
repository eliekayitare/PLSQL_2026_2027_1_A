-- ===========================================
-- script  : 03_validation_triggers
-- purpose : BEFORE row triggers that enforce student, enrollment and score rules
-- rules   : r1–r6, r9, r11
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- TRIGGER trg_students_validate
-- Fires BEFORE INSERT or UPDATE on STUDENTS.
-- Normalises name and email, defaults status to Active,
-- and rejects rows with a null/invalid email or unknown status.
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Normalise format
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    -- Default status for new rows
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_student_active;
    END IF;

    -- Validate email and status
    IF :NEW.email IS NULL
       OR INSTR(:NEW.email, '@') <= 1
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0
       OR :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated')
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'email or status invalid'
        );
    END IF;
END trg_students_validate;
/

-- TRIGGER trg_enrollments_before_insert
-- Fires BEFORE INSERT on ENROLLMENTS.
-- Defaults enrollment_date and status, then enforces r1 (active student)
-- and r4 (500-level GPA requirement).
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
BEGIN
    -- Set defaults
    IF :NEW.enrollment_date IS NULL THEN :NEW.enrollment_date := SYSDATE; END IF;
    IF :NEW.status IS NULL THEN :NEW.status := reg_constants_pkg.c_enrollment_active; END IF;

    SELECT status, gpa INTO v_status, v_gpa
      FROM students WHERE student_id = :NEW.student_id;

    SELECT course_code INTO v_course_code
      FROM courses WHERE course_id = :NEW.course_id;

    -- r1: student must be active
    IF v_status <> reg_constants_pkg.c_student_active THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            TO_CHAR(:NEW.student_id)
        );
    END IF;

    -- r4: 500-level courses require GPA >= 3.0
    IF REGEXP_LIKE(UPPER(v_course_code), '^[A-Z]{2}5[0-9]{2}$')
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_500_min
    THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, v_course_code);
    END IF;
END trg_enrollments_before_insert;
/

-- TRIGGER trg_enrollments_score
-- Fires BEFORE INSERT or UPDATE OF score, grade on ENROLLMENTS.
-- Prevents direct grade changes without a score update (r9),
-- validates score range (r5), rounds the score (r5) and sets the grade (r6).
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- r9: grade must not be changed without also changing the score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'update score instead of grade directly'
        );
    END IF;

    IF :NEW.score IS NOT NULL THEN
        -- r5: reject out-of-range scores
        IF :NEW.score < reg_constants_pkg.c_score_min
           OR :NEW.score > reg_constants_pkg.c_score_max
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                TO_CHAR(:NEW.score)
            );
        END IF;
        -- r5: round to nearest 0.5
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        -- r6: derive letter grade automatically
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    ELSE
        :NEW.grade := NULL;
    END IF;
END trg_enrollments_score;
/

-- TRIGGER trg_courses_protect
-- Fires BEFORE DELETE or UPDATE OF max_students on COURSES.
-- Prevents deleting a course that has enrollments (r9),
-- and prevents reducing capacity below the current active enrollment count.
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*) INTO v_count
          FROM enrollments WHERE course_id = :OLD.course_id;
        IF v_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code
            );
        END IF;

    ELSIF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*) INTO v_count
          FROM enrollments
         WHERE course_id = :OLD.course_id AND status = 'Active';
        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' || v_count || ' active'
            );
        END IF;
    END IF;
END trg_courses_protect;
/

-- Quick validity check
SELECT trigger_name, status
  FROM user_triggers
 WHERE trigger_name IN (
     'TRG_STUDENTS_VALIDATE',
     'TRG_ENROLLMENTS_BEFORE_INSERT',
     'TRG_ENROLLMENTS_SCORE',
     'TRG_COURSES_PROTECT'
 )
 ORDER BY trigger_name;
