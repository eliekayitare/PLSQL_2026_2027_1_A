-- ============================================================
-- Assignment 6 - Phase 2: BEFORE row-level validation triggers
-- Author : Ntwari Bukombe Fiston | ID: 29703
-- ============================================================

-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : clean and validate student data
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Ntwari Bukombe Fiston | ID: 29703
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));

  IF :NEW.status IS NULL THEN
    :NEW.status := 'Active';
  END IF;

  IF :NEW.email IS NULL
     OR INSTR(:NEW.email, '@') = 0
     OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid e-mail ' || NVL(:NEW.email, 'NULL'));
  END IF;

  IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid status ' || :NEW.status);
  END IF;
END trg_students_validate;
/
SHOW ERRORS TRIGGER trg_students_validate

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : defaults, active-student and GPA checks
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Ntwari Bukombe Fiston | ID: 29703
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
BEGIN
  -- R2: defaults
  IF :NEW.enrollment_date IS NULL THEN
    :NEW.enrollment_date := TRUNC(SYSDATE);
  END IF;
  IF :NEW.status IS NULL THEN
    :NEW.status := 'Active';
  END IF;

  -- look up student and course (other tables, so no mutating-table problem)
  BEGIN
    SELECT status, gpa INTO v_status, v_gpa
    FROM   students WHERE student_id = :NEW.student_id;
    SELECT course_code INTO v_code
    FROM   courses WHERE course_id = :NEW.course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN;   -- the foreign keys reject unknown students/courses
  END;

  -- R3
  IF v_status <> 'Active' THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
      'student ' || :NEW.student_id || ' is ' || v_status);
  END IF;

  -- R11: 500-level courses (e.g. CS501) need GPA >= 3.0
  IF REGEXP_LIKE(v_code, '5[0-9]{2}$') AND NVL(v_gpa, 0) < 3.0 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
      'student ' || :NEW.student_id || ' has GPA ' || NVL(TO_CHAR(v_gpa), 'NULL')
      || ', ' || v_code || ' needs 3.0');
  END IF;
END trg_enrollments_before_insert;
/
SHOW ERRORS TRIGGER trg_enrollments_before_insert

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Purpose : validate/round score, derive grade, block direct grade edits
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Ntwari Bukombe Fiston | ID: 29703
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
  -- R6: grade changed on its own (score not in the SET list)
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE')
     AND DECODE(:NEW.grade, :OLD.grade, 0, 1) = 1 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
      'change the score instead; grade ' || NVL(:OLD.grade, 'NULL') ||
      ' -> ' || NVL(:NEW.grade, 'NULL') || ' refused');
  END IF;

  IF :NEW.score IS NULL THEN
    :NEW.grade := NULL;
  ELSE
    -- R5: range check, rounding, derived grade
    IF :NEW.score < 0 OR :NEW.score > 100 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
        'score ' || :NEW.score || ' is outside 0 to 100');
    END IF;
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  END IF;
END trg_enrollments_score;
/
SHOW ERRORS TRIGGER trg_enrollments_score

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Purpose : protect courses that are in use / cut below current load
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Ntwari Bukombe Fiston | ID: 29703
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count NUMBER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_count
    FROM   enrollments WHERE course_id = :OLD.course_id;
    IF v_count > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
        :OLD.course_code || ' has ' || v_count || ' enrollment(s)');
    END IF;
  ELSIF UPDATING THEN
    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  course_id = :OLD.course_id AND status = 'Active';
    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
        :OLD.course_code || ' has ' || v_count || ' Active enrollments, new limit is '
        || :NEW.max_students);
    END IF;
  END IF;
END trg_courses_protect;
/
SHOW ERRORS TRIGGER trg_courses_protect
