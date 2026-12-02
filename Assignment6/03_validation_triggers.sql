-- =====================================================================
-- FILE    : 03_validation_triggers.sql           (Phase 2)
-- Purpose : row-level BEFORE triggers that clean and validate data
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Purpose : store names trimmed in proper case and e-mail in lower case,
--           default the status to 'Active', reject a bad e-mail or status
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at PLS_INTEGER;
BEGIN
    -- clean the values
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;

    -- e-mail must contain '@' and a '.' somewhere after it
    IF :NEW.email IS NOT NULL THEN
        v_at := INSTR(:NEW.email, '@');
        IF v_at = 0 OR INSTR(:NEW.email, '.', v_at + 1) = 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                'e-mail "' || :NEW.email || '" must contain @ and a dot after it');
        END IF;
    END IF;

    -- status must be one of the four allowed values
    IF :NEW.status NOT IN (reg_constants_pkg.c_status_active,
                           trg_support_pkg.c_status_inactive,
                           trg_support_pkg.c_status_suspended,
                           trg_support_pkg.c_status_graduated) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
            'status "' || :NEW.status || '" must be Active, Inactive, Suspended or Graduated');
    END IF;
END trg_students_validate;
/
SHOW ERRORS TRIGGER trg_students_validate

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Purpose : default the date and status of a new enrollment; only Active
--           students; 500-level courses need GPA >= 3.0.
--           Reads STUDENTS and COURSES only (never ENROLLMENTS), so there
--           is no mutating-table problem. Unknown student/course ids are
--           left to the foreign keys.
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status  students.status%TYPE;
    v_gpa     students.gpa%TYPE;
    v_code    courses.course_code%TYPE;
    v_level   NUMBER;
    v_found   BOOLEAN := TRUE;
BEGIN
    -- R2: defaults
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_enroll_active;
    END IF;

    -- look up the student and the course
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa
        FROM   students
        WHERE  student_id = :NEW.student_id;

        SELECT course_code INTO v_code
        FROM   courses
        WHERE  course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_found := FALSE;          -- the foreign key will reject it
    END;

    IF v_found THEN
        -- R3: only Active students
        IF v_status IS NULL OR v_status <> reg_constants_pkg.c_status_active THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                'student ' || :NEW.student_id || ' is ' || NVL(v_status, 'without status'));
        END IF;

        -- R11: 500-level course needs GPA >= 3.0
        v_level := TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+'));
        IF v_level BETWEEN reg_constants_pkg.c_level_500_min
                       AND reg_constants_pkg.c_level_500_max
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500_level THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                v_code || ' needs a GPA of ' || TO_CHAR(reg_constants_pkg.c_min_gpa_500_level, 'FM0.0')
                || ', student ' || :NEW.student_id || ' has '
                || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'no GPA'));
        END IF;
    END IF;
END trg_enrollments_before_insert;
/
SHOW ERRORS TRIGGER trg_enrollments_before_insert

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Purpose : the grade is never changed on its own; the score must be
--           0-100, is rounded to 0.5 and the grade is derived from it
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R6: an UPDATE that sets the grade but not the score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
            'enrollment ' || :OLD.enrollment_id
            || ' - change the score and the grade follows');
    END IF;

    IF INSERTING OR UPDATING('SCORE') THEN
        -- R5: range
        IF :NEW.score IS NOT NULL
           AND (:NEW.score < reg_constants_pkg.c_score_min
                OR :NEW.score > reg_constants_pkg.c_score_max) THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                'score ' || :NEW.score || ' is outside '
                || reg_constants_pkg.c_score_min || '-' || reg_constants_pkg.c_score_max);
        END IF;

        -- R5: rounding and derived grade (NULL score -> NULL grade)
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    END IF;
END trg_enrollments_score;
/
SHOW ERRORS TRIGGER trg_enrollments_score

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Purpose : a course with enrollments cannot be deleted; max_students
--           cannot drop below the current Active enrollments.
--           Reads ENROLLMENTS (another table), so no mutating problem.
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count PLS_INTEGER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' still has ' || v_count || ' enrollment(s)');
        END IF;

    ELSIF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status    = reg_constants_pkg.c_enroll_active;

        IF :NEW.max_students IS NULL OR :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' || v_count
                || ' Active enrollments, max_students cannot be '
                || NVL(TO_CHAR(:NEW.max_students), 'NULL'));
        END IF;
    END IF;
END trg_courses_protect;
/
SHOW ERRORS TRIGGER trg_courses_protect

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
ORDER  BY table_name, trigger_name;
