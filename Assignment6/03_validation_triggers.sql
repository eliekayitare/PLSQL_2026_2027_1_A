/* ============================================================================
   ASSIGNMENT 6 - GUARDING THE REGISTRAR DATA (TRIGGERS)
   Script  : 03_validation_triggers.sql   (Phase 2 - row-level BEFORE triggers)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   Note    : no trigger contains COMMIT or ROLLBACK; every error goes through
             trg_support_pkg.raise_error with a c_err_ constant.
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Purpose : cleans names (TRIM + INITCAP) and e-mail (LOWER), gives a
--           missing status the value 'Active', rejects an invalid e-mail
--           or status (-20101)
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));
  :NEW.status     := NVL(TRIM(:NEW.status), reg_constants_pkg.c_student_active);

  IF NOT trg_support_pkg.is_valid_email(:NEW.email) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
      'e-mail "' || :NEW.email || '" must contain @ and a dot after it');
  END IF;

  IF NOT trg_support_pkg.is_valid_student_status(:NEW.status) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
      'status "' || :NEW.status || '" is not Active, Inactive, Suspended or Graduated');
  END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Purpose : fills a missing enrollment_date / status, rejects students who
--           are not Active (-20102) and 500-level enrollments with a GPA
--           below 3.0 (-20109). It reads STUDENTS and COURSES only - never
--           ENROLLMENTS - so it cannot hit the mutating-table error.
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status       students.status%TYPE;
  v_gpa          students.gpa%TYPE;
  v_course_code  courses.course_code%TYPE;
BEGIN
  -- R2: defaults. TRUNC removes the time part: in the lab schema the column
  -- has DEFAULT SYSDATE, which Oracle applies BEFORE this trigger runs, so a
  -- missing date arrives here as SYSDATE with the time of day.
  :NEW.enrollment_date := TRUNC(NVL(:NEW.enrollment_date, SYSDATE));
  :NEW.status          := NVL(:NEW.status, reg_constants_pkg.c_enroll_active);

  -- Unknown student or course: leave it to the foreign keys.
  BEGIN
    SELECT status, gpa INTO v_status, v_gpa
      FROM students WHERE student_id = :NEW.student_id;
    SELECT course_code INTO v_course_code
      FROM courses WHERE course_id = :NEW.course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN;
  END;

  -- R3
  IF NVL(v_status, '-') != reg_constants_pkg.c_student_active THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
      'student ' || :NEW.student_id || ' is ' || NVL(v_status, 'without status'));
  END IF;

  -- R11
  IF REGEXP_SUBSTR(v_course_code, '[0-9]') = reg_constants_pkg.c_level_500_digit
     AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
      'student ' || :NEW.student_id || ' has GPA ' || NVL(TO_CHAR(v_gpa), 'none')
      || ', ' || v_course_code || ' needs ' || reg_constants_pkg.c_min_gpa_500);
  END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Purpose : rejects a grade change without a score change (-20105) and a
--           score outside 0-100 (-20104); otherwise rounds the score to
--           0.5 and derives the grade from it (NULL score -> NULL grade).
--           FOLLOWS makes it fire after trg_enrollments_before_insert on an
--           INSERT, so the firing order is fixed, not left to chance.
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
  -- R6: the grade may only change through the score
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
      'enrollment ' || :OLD.enrollment_id || ' - change the score, not the grade');
  END IF;

  -- R5: range
  IF :NEW.score < reg_constants_pkg.c_score_min
     OR :NEW.score > reg_constants_pkg.c_score_max THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
      'score ' || :NEW.score || ' is outside ' || reg_constants_pkg.c_score_min
      || '-' || reg_constants_pkg.c_score_max);
  END IF;

  -- R5: rounding and the derived grade (on INSERT and on any score update)
  IF INSERTING OR UPDATING('SCORE') THEN
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  END IF;
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Purpose : a course with enrollments cannot be deleted (-20106, instead of
--           ORA-02292); max_students cannot go below the number of Active
--           enrollments (-20107). It reads ENROLLMENTS, not COURSES.
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count NUMBER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_count
      FROM enrollments
     WHERE course_id = :OLD.course_id;

    IF v_count > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
        :OLD.course_code || ' still has ' || v_count || ' enrollment(s)');
    END IF;

  ELSIF UPDATING('MAX_STUDENTS') THEN
    SELECT COUNT(*) INTO v_count
      FROM enrollments
     WHERE course_id = :NEW.course_id
       AND status    = reg_constants_pkg.c_enroll_active;

    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
        :NEW.course_code || ' has ' || v_count || ' Active enrollments, max_students '
        || :NEW.max_students || ' is too low');
    END IF;
  END IF;
END trg_courses_protect;
/

SHOW ERRORS

-- ============================================================================
-- Phase 2 quick check (everything rolled back)
-- ============================================================================
DECLARE
  PROCEDURE expect (p_label IN VARCHAR2, p_code IN PLS_INTEGER) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_label || ' -> '
      || CASE WHEN SQLCODE = p_code THEN 'PASS ' ELSE 'FAIL ' END || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
  END expect;
BEGIN
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('grade-only update -> FAIL (no error)');
  EXCEPTION WHEN OTHERS THEN expect('grade-only update', trg_support_pkg.c_err_grade_change);
  END;

  BEGIN
    UPDATE enrollments SET score = -1 WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('score -1 -> FAIL (no error)');
  EXCEPTION WHEN OTHERS THEN expect('score -1', trg_support_pkg.c_err_invalid_score);
  END;

  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE('delete CS101 -> FAIL (no error)');
  EXCEPTION WHEN OTHERS THEN expect('delete CS101', trg_support_pkg.c_err_course_in_use);
  END;

  BEGIN
    UPDATE students SET email = 'no-at-sign' WHERE student_id = 1001;
    DBMS_OUTPUT.PUT_LINE('bad e-mail -> FAIL (no error)');
  EXCEPTION WHEN OTHERS THEN expect('bad e-mail', trg_support_pkg.c_err_invalid_student);
  END;

  ROLLBACK;
END;
/
