-- ===========================================
-- FILE    : 03_validation_triggers.sql
-- Phase 2 : Row-Level Validation Triggers
-- Student : Melissa | ID: 28478
-- ===========================================
-- Four BEFORE row-level triggers that enforce
-- data quality rules on STUDENTS, ENROLLMENTS
-- and COURSES regardless of how the data is
-- changed.
-- ===========================================

SET SERVEROUTPUT ON


-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R11 (name/email formatting),
--           R1 (valid status)
-- Author  : Melissa | ID: 28478
-- ===========================================
-- Cleans names and email by assigning to :NEW.
-- Gives a missing status the default 'Active'.
-- Rejects an invalid email (must contain @)
-- or an invalid status.

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Normalise names to proper case and trim whitespace
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- Normalise email to lower case
    :NEW.email := LOWER(TRIM(:NEW.email));

    -- Default missing status to Active
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;

    -- Reject invalid email (must contain @)
    IF :NEW.email IS NOT NULL
    AND INSTR(:NEW.email, '@') = 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email must contain @: ' || :NEW.email);
    END IF;

    -- Reject invalid status
    IF :NEW.status NOT IN ('Active','Inactive','Suspended','Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status: ' || :NEW.status);
    END IF;
END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R1 (student active), R4 (GPA),
--           R2 (enrollment date/status default)
-- Author  : Melissa | ID: 28478
-- ===========================================
-- Fills missing enrollment_date and status.
-- Rejects insert if student is not Active.
-- Rejects insert into 500-level course if
-- student GPA < 3.0.
-- Foreign keys already handle unknown student/
-- course IDs - no need to repeat those checks.

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_num    VARCHAR2(10);
BEGIN
    -- Default enrollment_date to today
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    -- Default status to Active
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_enroll_status;
    END IF;

    -- Fetch student status and GPA
    SELECT status, gpa
      INTO v_status, v_gpa
      FROM students
     WHERE student_id = :NEW.student_id;

    -- R1: student must be Active
    IF v_status <> reg_constants_pkg.c_status_active THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id
            || ' has status: ' || v_status);
    END IF;

    -- R4: 500-level courses need GPA >= 3.0
    SELECT course_code INTO v_code
      FROM courses WHERE course_id = :NEW.course_id;

    v_num := REGEXP_REPLACE(v_code, '[^0-9]', '');
    IF SUBSTR(v_num, 1, 1) = '5' THEN
        IF NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_min_500 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                v_code || ' requires GPA >= '
                || reg_constants_pkg.c_gpa_min_500
                || ', student GPA is ' || NVL(v_gpa, 0));
        END IF;
    END IF;
END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5 (score range), R6 (grade)
-- Author  : Melissa | ID: 28478
-- ===========================================
-- Uses INSERTING / UPDATING predicates.
-- Rejects grade change without score change.
-- Rejects score outside 0-100.
-- Rounds score with reg_util_pkg.round_score.
-- Sets grade with reg_util_pkg.letter_grade
-- so the grade is always correct.

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- Reject grade change without score change (R6)
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Grade cannot be set independently of score');
    END IF;

    -- Only validate when a score is being set
    IF :NEW.score IS NOT NULL THEN
        -- R5: score must be in range 0-100
        IF :NEW.score < reg_constants_pkg.c_score_min
        OR :NEW.score > reg_constants_pkg.c_score_max THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score
                || ' is outside range '
                || reg_constants_pkg.c_score_min
                || '-' || reg_constants_pkg.c_score_max);
        END IF;

        -- R5: round to nearest 0.5
        :NEW.score := reg_util_pkg.round_score(:NEW.score);

        -- R6: always compute grade from the rounded score
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    END IF;
END;
/


-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R8 (no delete if enrolled),
--           R9 (capacity cannot go below active)
-- Author  : Melissa | ID: 28478
-- ===========================================
-- Rejects deletion of a course that has any
-- enrollments (gives a clear message instead
-- of the ORA-02292 FK error).
-- Rejects a new max_students lower than the
-- current number of active enrollments.

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_active NUMBER;
BEGIN
    IF DELETING THEN
        -- Count all enrollments (any status)
        SELECT COUNT(*) INTO v_active
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_active > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' has '
                || v_active || ' enrollment(s) - cannot delete');
        END IF;
    END IF;

    IF UPDATING('MAX_STUDENTS') THEN
        -- Count active enrollments
        SELECT COUNT(*) INTO v_active
          FROM enrollments
         WHERE course_id = :OLD.course_id
           AND status    = reg_constants_pkg.c_status_active;

        IF :NEW.max_students < v_active THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' || v_active
                || ' active enrollments; cannot set max to '
                || :NEW.max_students);
        END IF;
    END IF;
END;
/


-- ===========================================
-- Confirm all 4 triggers compiled and are VALID
-- ===========================================
PROMPT === Phase 2 Triggers ===
SELECT trigger_name, trigger_type, triggering_event,
       table_name, status
  FROM user_triggers
 WHERE trigger_name IN (
       'TRG_STUDENTS_VALIDATE',
       'TRG_ENROLLMENTS_BEFORE_INSERT',
       'TRG_ENROLLMENTS_SCORE',
       'TRG_COURSES_PROTECT')
 ORDER BY trigger_name;


-- ===========================================
-- Quick tests
-- ===========================================

-- Test trg_students_validate: bad email
PROMPT === Test: bad email (should raise -20101) ===
BEGIN
    BEGIN
        UPDATE students SET email = 'BADMAIL'
         WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
        ROLLBACK;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;
END;
/

-- Test trg_students_validate: name normalisation
PROMPT === Test: name normalised to INITCAP ===
DECLARE
    v_name VARCHAR2(100);
BEGIN
    UPDATE students SET first_name = 'alice', last_name = 'JOHNSON'
     WHERE student_id = 1001;
    SELECT first_name || ' ' || last_name INTO v_name
      FROM students WHERE student_id = 1001;
    DBMS_OUTPUT.PUT_LINE('Name after update: ' || v_name);
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
END;
/

-- Test trg_enrollments_score: out of range
PROMPT === Test: score 105 (should raise -20104) ===
BEGIN
    BEGIN
        UPDATE enrollments SET score = 105
         WHERE enrollment_id = 76;
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
        ROLLBACK;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;
END;
/

-- Test trg_courses_protect: reduce capacity below enrolled
PROMPT === Test: set max_students below active (should raise -20107) ===
BEGIN
    BEGIN
        UPDATE courses SET max_students = 1
         WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
        ROLLBACK;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;
END;
/
