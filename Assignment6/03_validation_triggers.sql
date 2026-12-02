-- =====================================================================
-- FILE   : 03_validation_triggers.sql   (Phase 2)
-- Project: INSY 8311 - Assignment 6 - Guarding the Registrar Data
-- Author : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- Order of the row-level BEFORE triggers on an INSERT into ENROLLMENTS:
--   trg_enrollments_before_insert  ->  trg_enrollments_score
-- (the second is created with FOLLOWS, so the order is guaranteed)
-- =====================================================================

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
  -- clean the values by assigning to :NEW
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));

  -- a missing status becomes Active
  IF :NEW.status IS NULL THEN
    :NEW.status := reg_constants_pkg.c_student_active;
  END IF;

  -- e-mail (when given) needs an '@' and a '.' after it
  IF :NEW.email IS NOT NULL
     AND (INSTR(:NEW.email, '@') = 0
          OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid e-mail ' || :NEW.email);
  END IF;

  -- status must be one of the four allowed values
  IF :NEW.status NOT IN (reg_constants_pkg.c_student_active,
                         'Inactive', 'Suspended', 'Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid status ' || :NEW.status);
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
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status      students.status%TYPE;
  v_gpa         students.gpa%TYPE;
  v_course_code courses.course_code%TYPE;
BEGIN
  -- R2: defaults
  IF :NEW.enrollment_date IS NULL THEN
    :NEW.enrollment_date := SYSDATE;
  END IF;
  IF :NEW.status IS NULL THEN
    :NEW.status := reg_constants_pkg.c_enrollment_active;
  END IF;

  -- look up the student and the course (other tables: no mutating problem).
  -- Unknown ids are left to the foreign keys, which reject them.
  BEGIN
    SELECT status, gpa INTO v_status, v_gpa
    FROM   students WHERE student_id = :NEW.student_id;

    SELECT course_code INTO v_course_code
    FROM   courses WHERE course_id = :NEW.course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN;
  END;

  -- R3: only Active students may be enrolled
  IF v_status <> reg_constants_pkg.c_student_active THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
        'student ' || :NEW.student_id || ' is ' || v_status);
  END IF;

  -- R11: 500-level courses need a minimum GPA
  IF SUBSTR(v_course_code, -3, 1) = reg_constants_pkg.c_advanced_digit
     AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
        'student ' || :NEW.student_id || ' has GPA ' || NVL(TO_CHAR(v_gpa), 'NULL') ||
        ', ' || v_course_code || ' needs ' || reg_constants_pkg.c_min_gpa_500);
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
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
  -- R6: the grade cannot be changed on its own
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE')
     AND NVL(:NEW.grade, '~') <> NVL(:OLD.grade, '~') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
        'enrollment ' || :OLD.enrollment_id || ': change the score instead');
  END IF;

  -- R5: score range
  IF :NEW.score IS NOT NULL
     AND (:NEW.score < reg_constants_pkg.c_score_min
          OR :NEW.score > reg_constants_pkg.c_score_max) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
        'score ' || :NEW.score || ' is outside ' ||
        reg_constants_pkg.c_score_min || ' to ' || reg_constants_pkg.c_score_max);
  END IF;

  -- R5: round the score, derive the grade (NULL stays NULL)
  :NEW.score := reg_util_pkg.round_score(:NEW.score);
  :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/
SHOW ERRORS TRIGGER trg_enrollments_score

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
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
          :OLD.course_code || ' still has ' || v_count || ' enrollment(s)');
    END IF;

  ELSIF UPDATING THEN
    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  course_id = :NEW.course_id
    AND    status    = reg_constants_pkg.c_enrollment_active;

    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
          :NEW.course_code || ' has ' || v_count ||
          ' Active enrollments, max_students cannot be ' || :NEW.max_students);
    END IF;
  END IF;
END trg_courses_protect;
/
SHOW ERRORS TRIGGER trg_courses_protect

-- ---------------------------------------------------------------------
-- Status of the four triggers
-- ---------------------------------------------------------------------
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
ORDER  BY trigger_name;

-- ---------------------------------------------------------------------
-- Quick test, plain SQL (everything is undone by the ROLLBACK at the end)
-- ---------------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
  v_id     NUMBER;
  v_enr    NUMBER;
  v_name   VARCHAR2(200);
  v_status VARCHAR2(20);
  v_score  NUMBER;
  v_grade  VARCHAR2(2);

  PROCEDURE chk (p_test IN VARCHAR2, p_expected IN PLS_INTEGER,
                 p_code IN NUMBER,   p_msg IN VARCHAR2) IS
  BEGIN
    IF p_code = p_expected THEN
      DBMS_OUTPUT.PUT_LINE(p_test || ' PASS ' || p_msg);
    ELSE
      DBMS_OUTPUT.PUT_LINE(p_test || ' FAIL ' || p_msg);
    END IF;
  END chk;
BEGIN
  SELECT MAX(student_id) + 1 INTO v_id FROM students;

  -- T1: names, e-mail, default status
  INSERT INTO students (student_id, first_name, last_name, email)
  VALUES (v_id, ' jane ', ' DOE', 'Jane.Doe@Email.com');
  SELECT first_name || '/' || last_name || '/' || email || '/' || status
  INTO   v_name FROM students WHERE student_id = v_id;
  DBMS_OUTPUT.PUT_LINE('T1 stored: ' || v_name || ' (expected Jane/Doe/jane.doe@email.com/Active)');

  -- T2: invalid e-mail
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_id + 1, 'Bad', 'Mail', 'jane.doe-at-email');
    DBMS_OUTPUT.PUT_LINE('T2 FAIL: no error');
  EXCEPTION WHEN OTHERS THEN
    chk('T2', trg_support_pkg.c_err_invalid_student, SQLCODE, SQLERRM);
  END;

  -- T3: invalid status
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    DBMS_OUTPUT.PUT_LINE('T3 FAIL: no error');
  EXCEPTION WHEN OTHERS THEN
    chk('T3', trg_support_pkg.c_err_invalid_student, SQLCODE, SQLERRM);
  END;

  -- T4: enrollment with defaults
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (enrollment_seq.NEXTVAL, 1010, 103)
  RETURNING enrollment_id INTO v_enr;
  SELECT status INTO v_status FROM enrollments WHERE enrollment_id = v_enr;
  DBMS_OUTPUT.PUT_LINE('T4 status = ' || v_status || ' (expected Active)');

  -- T5: GPA too low for a 500-level course
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1016, 110);
    DBMS_OUTPUT.PUT_LINE('T5 FAIL: no error');
  EXCEPTION WHEN OTHERS THEN
    chk('T5', trg_support_pkg.c_err_gpa_too_low, SQLCODE, SQLERRM);
  END;

  -- T6: score rounding and grade
  UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_enr;
  SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = v_enr;
  DBMS_OUTPUT.PUT_LINE('T6 score/grade = ' || v_score || '/' || v_grade || ' (expected 87.5/B)');

  -- T7: score out of range
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('T7 FAIL: no error');
  EXCEPTION WHEN OTHERS THEN
    chk('T7', trg_support_pkg.c_err_invalid_score, SQLCODE, SQLERRM);
  END;

  -- T8: grade changed on its own
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('T8 FAIL: no error');
  EXCEPTION WHEN OTHERS THEN
    chk('T8', trg_support_pkg.c_err_grade_change, SQLCODE, SQLERRM);
  END;

  -- T9: delete a course that has enrollments
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE('T9 FAIL: no error');
  EXCEPTION WHEN OTHERS THEN
    chk('T9', trg_support_pkg.c_err_course_in_use, SQLCODE, SQLERRM);
  END;

  -- T10: capacity below the current Active enrollments of course 115
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('T10 FAIL: no error');
  EXCEPTION WHEN OTHERS THEN
    chk('T10', trg_support_pkg.c_err_capacity_too_low, SQLCODE, SQLERRM);
  END;

  ROLLBACK;
END;
/