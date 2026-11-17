-- =====================================================================
-- Assignment 6 - Script 03 : row-level validation triggers (Phase 2)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200

-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : cleans names and e-mail, defaults the status, rejects an
--           invalid e-mail or status
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- clean the values by assigning to :NEW (BEFORE trigger)
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_student_active;
    END IF;

    -- a missing e-mail is left to the column's own NOT NULL rule
    IF :NEW.email IS NOT NULL
       AND NOT trg_support_pkg.valid_email(:NEW.email) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
            'e-mail "' || :NEW.email || '" needs an @ and a dot after it');
    END IF;

    IF NOT trg_support_pkg.valid_student_status(:NEW.status) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
            'status "' || :NEW.status || '" is not allowed');
    END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : fills a missing date and status, rejects an enrollment of
--           a student who is not Active or whose GPA is too low for a
--           500-level course
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status  students.status%TYPE;
    v_gpa     students.gpa%TYPE;
    v_code    courses.course_code%TYPE;
BEGIN
    -- R2
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_enrollment_active;
    END IF;

    -- MAX() gives NULL instead of NO_DATA_FOUND for an unknown ID; the
    -- foreign keys reject unknown students and courses, so that check
    -- is not repeated here. (Reading STUDENTS and COURSES is allowed:
    -- they are not the table this trigger is defined on.)
    SELECT MAX(status), MAX(gpa)
    INTO   v_status, v_gpa
    FROM   students
    WHERE  student_id = :NEW.student_id;

    SELECT MAX(course_code)
    INTO   v_code
    FROM   courses
    WHERE  course_id = :NEW.course_id;

    -- R3
    IF v_status IS NOT NULL
       AND v_status <> reg_constants_pkg.c_student_active THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
            'student ' || :NEW.student_id || ' is ' || v_status);
    END IF;

    -- R11: 500-level = first digit of the course code
    IF REGEXP_SUBSTR(v_code, '[0-9]') = reg_constants_pkg.c_level_500_digit
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_min_500 THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
            'student ' || :NEW.student_id || ' has GPA ' || NVL(TO_CHAR(v_gpa), 'none')
            || ', ' || v_code || ' needs ' || reg_constants_pkg.c_gpa_min_500);
    END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Purpose : rejects a grade change without a score change and a score
--           outside 0-100; otherwise rounds the score and derives the
--           grade from it
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- Note    : FOLLOWS makes it fire after trg_enrollments_before_insert
--           on an INSERT, so the firing order is always the same
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
    -- R6: the grade may not be set on its own
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
            'enrollment ' || :OLD.enrollment_id || ' grade ' || NVL(:OLD.grade, '-')
            || ' -> ' || NVL(:NEW.grade, '-') || ' without a new score');
    END IF;

    -- R5: range
    IF :NEW.score < reg_constants_pkg.c_score_min
       OR :NEW.score > reg_constants_pkg.c_score_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
            'score ' || :NEW.score || ' is outside '
            || reg_constants_pkg.c_score_min || '-' || reg_constants_pkg.c_score_max);
    END IF;

    -- R5 rounding and R6 grade (NULL score -> NULL grade), works on
    -- INSERTING and UPDATING alike
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Purpose : blocks deleting a course that has enrollments, and blocks
--           a max_students below the current Active enrollments
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- Note    : counts ENROLLMENTS directly. reg_util_pkg.seats_left cannot
--           be used here because it reads COURSES, the table this
--           trigger is on (ORA-04091 mutating table).
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' has ' || v_count || ' enrollment(s)');
        END IF;

    ELSIF UPDATING THEN
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status    = reg_constants_pkg.c_enrollment_active;

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' || v_count || ' Active enrollments, '
                || 'max_students cannot be ' || :NEW.max_students);
        END IF;
    END IF;
END trg_courses_protect;
/

-- ---------------------------------------------------------------------
-- Compilation check: every trigger VALID and ENABLED
-- (if one is INVALID, run SHOW ERRORS TRIGGER <name> to see why)
-- ---------------------------------------------------------------------
SELECT t.trigger_name, t.table_name, t.trigger_type, t.triggering_event,
       t.status AS enabled, o.status AS compiled
FROM   user_triggers t
       JOIN user_objects o
         ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
WHERE  t.trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                          'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
ORDER  BY t.table_name, t.trigger_name;
