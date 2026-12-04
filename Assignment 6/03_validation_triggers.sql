-- Nziza Ian | ID: 29188

-- ============================================
-- TRIGGER : trg_students_validate
-- Purpose : Clean names/e-mail, default status, reject invalid e-mail or status
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Nziza Ian | ID: 29188
-- ============================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
  v_at PLS_INTEGER;
BEGIN
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));
  :NEW.status     := NVL(TRIM(:NEW.status), 'Active');
  v_at := NVL(INSTR(:NEW.email, '@'), 0);
  IF v_at < 2 OR INSTR(:NEW.email, '.', v_at + 2) = 0 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'invalid e-mail ' || :NEW.email);
  END IF;
  IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'invalid status ' || :NEW.status);
  END IF;
END trg_students_validate;
/

-- ============================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : Default date/status, require active student, GPA rule for 500-level
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Nziza Ian | ID: 29188
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
BEGIN
  :NEW.enrollment_date := NVL(:NEW.enrollment_date, TRUNC(SYSDATE));
  :NEW.status          := NVL(:NEW.status, 'Active');

  SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = :NEW.student_id;
  SELECT course_code INTO v_code FROM courses WHERE course_id = :NEW.course_id;

  IF v_status <> 'Active' THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
      'student ' || :NEW.student_id || ' is ' || v_status);
  END IF;
  IF REGEXP_LIKE(v_code, '5[0-9]{2}$') AND NVL(v_gpa, 0) < 3.0 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
      'student ' || :NEW.student_id || ' has GPA ' || v_gpa || ' for ' || v_code);
  END IF;
END trg_enrollments_before_insert;
/

-- ============================================
-- TRIGGER : trg_enrollments_score
-- Purpose : Validate and round score, derive grade, block direct grade changes
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Nziza Ian | ID: 29188
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
      'enrollment ' || :OLD.enrollment_id);
  END IF;
  IF :NEW.score IS NULL THEN
    :NEW.grade := NULL;
  ELSE
    IF :NEW.score < 0 OR :NEW.score > 100 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score, 'score ' || :NEW.score);
    END IF;
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  END IF;
END trg_enrollments_score;
/

-- ============================================
-- TRIGGER : trg_courses_protect
-- Purpose : Block deleting used courses and lowering capacity below enrollment
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Nziza Ian | ID: 29188
-- ============================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count PLS_INTEGER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_count FROM enrollments WHERE course_id = :OLD.course_id;
    IF v_count > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
        :OLD.course_code || ' has ' || v_count || ' enrollments');
    END IF;
  ELSE
    SELECT COUNT(*) INTO v_count FROM enrollments
    WHERE course_id = :OLD.course_id AND status = 'Active';
    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
        :OLD.course_code || ' has ' || v_count || ' active enrollments, new limit ' || :NEW.max_students);
    END IF;
  END IF;
END trg_courses_protect;
/
