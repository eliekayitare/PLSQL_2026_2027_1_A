-- =============================================================================
-- TRIGGER: trg_students_validate
-- Table  : STUDENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT OR UPDATE
-- Rules  : R1
-- Author : Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at PLS_INTEGER;
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    v_at := INSTR(:NEW.email, '@');
    IF :NEW.email IS NULL
       OR v_at <= 1
       OR INSTR(:NEW.email, '.', v_at + 1) = 0
       OR :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'email must contain @ and a later dot; status must be Active, Inactive, Suspended or Graduated'
        );
    END IF;
END;
/

-- =============================================================================
-- TRIGGER: trg_enrollments_before_insert
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT
-- Rules  : R2, R3, R11
-- Author : Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_level       NUMBER;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    SELECT status, gpa
      INTO v_status, v_gpa
      FROM students
     WHERE student_id = :NEW.student_id;

    SELECT course_code
      INTO v_course_code
      FROM courses
     WHERE course_id = :NEW.course_id;

    IF v_status IS NULL OR v_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'student ' || :NEW.student_id || ' has status ' || NVL(v_status, 'NULL')
        );
    END IF;

    v_level := TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));
    IF v_level >= 500 AND v_level < 600 AND NVL(v_gpa, 0) < 3.0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            v_course_code || ' requires GPA >= 3.0 (student GPA is ' || NVL(TO_CHAR(v_gpa, 'FM990.00'), 'NULL') || ')'
        );
    END IF;
END;
/

-- =============================================================================
-- TRIGGER: trg_enrollments_score
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules  : R5, R6
-- Author : Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'change score to derive the grade'
        );
    END IF;

    IF :NEW.score IS NOT NULL THEN
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'received ' || TO_CHAR(:NEW.score)
            );
        END IF;
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
    END IF;

    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END;
/

-- =============================================================================
-- TRIGGER: trg_courses_protect
-- Table  : COURSES
-- Timing : BEFORE  Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules  : R9
-- Author : Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count PLS_INTEGER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
          INTO v_count
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' has ' || v_count || ' enrollment rows'
            );
        END IF;
    ELSIF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
          INTO v_count
          FROM enrollments
         WHERE course_id = :OLD.course_id
           AND status = 'Active';

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' || v_count || ' Active enrollments'
            );
        END IF;
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_students_validate
SHOW ERRORS TRIGGER trg_enrollments_before_insert
SHOW ERRORS TRIGGER trg_enrollments_score
SHOW ERRORS TRIGGER trg_courses_protect



CREATE OR REPLACE TRIGGER trg_capacity_bad_demo
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_active PLS_INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_active
      FROM enrollments
     WHERE course_id = :NEW.course_id
       AND status = 'Active';
END;
/

INSERT INTO enrollments (enrollment_id, student_id, course_id)
SELECT (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments), 1010, 103
  FROM dual;

DROP TRIGGER trg_capacity_bad_demo;