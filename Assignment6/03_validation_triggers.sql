-- ============================================================
-- 03_validation_triggers.sql (Phase 2: Row-Level BEFORE Triggers)
-- AUCA Course: INSY 8311
-- Project: Guarding the Registrar Data - Triggers
--  Names   :INEMA MARIE MERVEILLE
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Names   :INEMA MARIE MERVEILLE
-- ============================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_pos  PLS_INTEGER;
    v_dot_pos PLS_INTEGER;
BEGIN

    -- Clean names and email
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    -- Default status to Active when missing
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;

    -- Validate email contains '@' and a '.' after '@'
    v_at_pos  := INSTR(NVL(:NEW.email, ''), '@');
    v_dot_pos := INSTR(NVL(:NEW.email, ''), '.', v_at_pos + 1);

    IF v_at_pos <= 1 OR v_dot_pos <= v_at_pos + 1 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid e-mail format (' || NVL(:NEW.email, 'NULL') || ')'
        );
    END IF;

    -- Validate allowed status values
    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status (' || :NEW.status || ')'
        );
    END IF;

END trg_students_validate;
/

-- ============================================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : [Your Name] | ID: [Your ID]
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_stu_status  students.status%TYPE;
    v_stu_gpa     students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_num  NUMBER;
BEGIN

    -- Rule R2: Default enrollment_date and status when not supplied
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;

    -- Look up student status and GPA (foreign key handles missing student)
    BEGIN
        SELECT status, gpa
        INTO v_stu_status, v_stu_gpa
        FROM students
        WHERE student_id = :NEW.student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;
    END;

    -- Rule R3: Only Active students may be enrolled
    IF NVL(v_stu_status, 'UNKNOWN') <> reg_constants_pkg.c_status_active THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' status is ' || v_stu_status
        );
    END IF;

    -- Look up course code for 500-level check (foreign key handles missing course)
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;
    END;

    -- Rule R11: 500-level courses require GPA >= 3.0
    v_course_num := NVL(
        TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+')),
        0
    );

    IF v_course_num >= reg_constants_pkg.c_level_500_min
       AND NVL(v_stu_gpa, 0) < reg_constants_pkg.c_level_500_min_gpa THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            v_course_code || ' requires GPA >= ' ||
            TO_CHAR(reg_constants_pkg.c_level_500_min_gpa, 'FM0.0') ||
            ' (student GPA is ' || TO_CHAR(NVL(v_stu_gpa, 0), 'FM0.00') || ')'
        );
    END IF;

END trg_enrollments_before_insert;
/

-- ============================================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : [Your Name] | ID: [Your ID]
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN

    -- Rule R6: Grade cannot be changed on its own without changing score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Cannot update GRADE directly on enrollment ' || :NEW.enrollment_id
        );
    END IF;

    -- Rule R5: Validate score range, round to nearest 0.5, derive grade
    IF :NEW.score IS NULL THEN

        :NEW.grade := NULL;

    ELSE

        IF :NEW.score < reg_constants_pkg.c_score_min
           OR :NEW.score > reg_constants_pkg.c_score_max THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score || ' is outside 0..100'
            );
        END IF;

        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

    END IF;

END trg_enrollments_score;
/

-- ============================================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : [Your Name] | ID: [Your ID]
-- ============================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total_enr  NUMBER;
    v_active_enr NUMBER;
BEGIN

    -- Rule R9a: Prevent deleting a course that still has any enrollments
    IF DELETING THEN

        SELECT COUNT(*)
        INTO v_total_enr
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_total_enr > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' still has ' || v_total_enr || ' enrollment(s)'
            );
        END IF;

    END IF;

    -- Rule R9b: Prevent lowering max_students below current Active enrollments
    IF UPDATING('MAX_STUDENTS') THEN

        SELECT COUNT(*)
        INTO v_active_enr
        FROM enrollments
        WHERE course_id = :NEW.course_id
          AND status = reg_constants_pkg.c_status_active;

        IF :NEW.max_students < v_active_enr THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :NEW.course_code || ' has ' || v_active_enr ||
                ' Active enrollments (cannot set max_students to ' ||
                :NEW.max_students || ')'
            );
        END IF;

    END IF;

END trg_courses_protect;
/
