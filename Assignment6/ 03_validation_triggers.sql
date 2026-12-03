-- Phase 2 : Row-level validation triggers (BEFORE)
-- ============================================================

-- ============================================
-- TRIGGER : trg_students_validate
-- Purpose : clean names/e-mail, default status, validate e-mail/status
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : MUGISHA DAVID ID: 28351
-- ============================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));
  :NEW.status     := NVL(TRIM(:NEW.status), 'Active');

  IF :NEW.status NOT IN ('Active','Inactive','Suspended','Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid status ''' || :NEW.status || '''');
  END IF;

  -- NULL e-mail is left to the column's own NOT NULL constraint (design decision)
  IF :NEW.email IS NOT NULL
     AND (INSTR(:NEW.email, '@') = 0
          OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid e-mail ''' || :NEW.email || '''');
  END IF;
END trg_students_validate;
/
-- ============================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : defaults, student must be Active, GPA rule for 500-level
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : MUGISHA DAVID ID: 28351
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
BEGIN
  -- R2
  :NEW.enrollment_date := NVL(:NEW.enrollment_date, TRUNC(SYSDATE));
  :NEW.status          := NVL(:NEW.status, 'Active');

  -- look up student and course; unknown keys are left to the foreign keys
  BEGIN
    SELECT status, gpa INTO v_status, v_gpa
    FROM   students WHERE student_id = :NEW.student_id;
    SELECT course_code INTO v_code
    FROM   courses  WHERE course_id  = :NEW.course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN;
  END;

  -- R3
  IF v_status <> 'Active' THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                'student ' || :NEW.student_id || ' is ' || v_status);
  END IF;

  -- R11 (500-level = first digit of the 3-digit number is 5; NULL GPA counts as too low)
  IF REGEXP_LIKE(v_code, '5[0-9]{2}$') AND NVL(v_gpa, 0) < 3.0 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                v_code || ' needs GPA >= 3.0, student has '
                                || NVL(TO_CHAR(v_gpa), 'none'));
  END IF;
END trg_enrollments_before_insert;
/

-- ============================================
-- TRIGGER : trg_enrollments_score
-- Purpose : validate/round score, derive grade, block direct grade edits
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : MUGISHA DAVID ID: 28351
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
  -- R6: grade changed while score is not changed
  IF UPDATING('GRADE')
     AND NVL(:NEW.grade, '~') <> NVL(:OLD.grade, '~')
     AND NVL(:NEW.score, -1)  =  NVL(:OLD.score, -1) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                'enrollment ' || :OLD.enrollment_id
                                || ': change the score, not the grade');
  END IF;

  -- R5
  IF :NEW.score IS NULL THEN
    :NEW.grade := NULL;
  ELSE
    IF :NEW.score < 0 OR :NEW.score > 100 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                  'score ' || :NEW.score || ' is outside 0-100');
    END IF;
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  END IF;
END trg_enrollments_score;
/

-- ============================================
-- TRIGGER : trg_courses_protect
-- Purpose : no delete of used courses; no capacity below Active count
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : MUGISHA DAVID ID: 28351
-- ============================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_cnt PLS_INTEGER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_cnt FROM enrollments WHERE course_id = :OLD.course_id;
    IF v_cnt > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                  :OLD.course_code || ' has ' || v_cnt || ' enrollment(s)');
    END IF;
  ELSIF UPDATING('MAX_STUDENTS') THEN
    SELECT COUNT(*) INTO v_cnt FROM enrollments
    WHERE  course_id = :OLD.course_id AND status = 'Active';
    IF :NEW.max_students < v_cnt THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                  :OLD.course_code || ' has ' || v_cnt
                                  || ' Active, new max is ' || :NEW.max_students);
    END IF;
  END IF;
END trg_courses_protect;
/

