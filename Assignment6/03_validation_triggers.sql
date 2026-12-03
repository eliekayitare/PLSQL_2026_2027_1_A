-- ============================================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON STUDENTS
FOR EACH ROW
BEGIN
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));

  IF :NEW.status IS NULL THEN
    :NEW.status := 'Active';
  END IF;

  IF :NEW.email NOT LIKE '%@%.%' THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
      'email ' || :NEW.email);
  END IF;

  IF :NEW.status NOT IN ('Active','Inactive','Suspended','Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
      'status ' || :NEW.status);
  END IF;
END;
/

-- ============================================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON ENROLLMENTS
FOR EACH ROW
DECLARE
  v_student_status STUDENTS.status%TYPE;
  v_gpa            STUDENTS.gpa%TYPE;
  v_course_code    COURSES.course_code%TYPE;
BEGIN
  IF :NEW.enrollment_date IS NULL THEN
    :NEW.enrollment_date := TRUNC(SYSDATE);
  END IF;
  IF :NEW.status IS NULL THEN
    :NEW.status := 'Active';
  END IF;

  SELECT status, gpa INTO v_student_status, v_gpa
  FROM   STUDENTS WHERE student_id = :NEW.student_id;

  SELECT course_code INTO v_course_code
  FROM   COURSES WHERE course_id = :NEW.course_id;

  IF v_student_status <> 'Active' THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
      'student ' || :NEW.student_id);
  END IF;

  IF SUBSTR(v_course_code, 3, 1) = '5' AND NVL(v_gpa, 0) < 3.0 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
      v_course_code || ' requires GPA >= 3.0 (student GPA ' || v_gpa || ')');
  END IF;
END;
/

-- ============================================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON ENROLLMENTS
FOR EACH ROW
BEGIN
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
    IF NVL(:NEW.grade, '~') <> NVL(:OLD.grade, '~') THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
        'enrollment ' || :NEW.enrollment_id);
    END IF;
  END IF;

  IF :NEW.score IS NOT NULL THEN
    IF :NEW.score < 0 OR :NEW.score > 100 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
        TO_CHAR(:NEW.score));
    END IF;
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  ELSE
    :NEW.grade := NULL;
  END IF;
END;
/

-- ============================================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON COURSES
FOR EACH ROW
DECLARE
  v_total      NUMBER;
  v_active_cnt NUMBER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_total FROM ENROLLMENTS WHERE course_id = :OLD.course_id;
    IF v_total > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
        :OLD.course_code || ' has ' || v_total || ' enrollment(s)');
    END IF;
  ELSIF UPDATING('MAX_STUDENTS') THEN
    SELECT COUNT(*) INTO v_active_cnt
    FROM   ENROLLMENTS
    WHERE  course_id = :OLD.course_id AND status = 'Active';
    IF :NEW.max_students < v_active_cnt THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
        :OLD.course_code || ' has ' || v_active_cnt || ' active');
    END IF;
  END IF;
END;
/