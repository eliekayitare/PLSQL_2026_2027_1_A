-- =====================================================================
-- INSY 8311 - Assignment 6 : Guarding the Registrar Data (Triggers)
-- Script  : 03_validation_triggers.sql   (Phase 2 - BEFORE row triggers)
-- Author  : Umubyeyi Alida | ID: 26459
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
   -- clean the data
   :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
   :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
   :NEW.email      := LOWER(TRIM(:NEW.email));
   :NEW.status     := NVL(:NEW.status, reg_constants_pkg.c_status_active);

   -- validate
   IF NOT trg_support_pkg.is_valid_email(:NEW.email) THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
         'e-mail "' || :NEW.email || '" must contain @ and a . after it');
   END IF;

   IF NOT trg_support_pkg.is_valid_status(:NEW.status) THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
         'status "' || :NEW.status
         || '" must be Active, Inactive, Suspended or Graduated');
   END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
-- Reads STUDENTS and COURSES only (never ENROLLMENTS) -> no mutating table.
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
   v_status  students.status%TYPE;
   v_gpa     students.gpa%TYPE;
   v_code    courses.course_code%TYPE;
BEGIN
   -- R2: defaults when not supplied
   :NEW.enrollment_date := NVL(:NEW.enrollment_date, TRUNC(SYSDATE));
   :NEW.status          := NVL(:NEW.status, reg_constants_pkg.c_enrollment_active);

   -- Unknown student or course: do nothing here, the foreign key
   -- rejects the row right after this trigger (no repeated check).
   BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM   students
      WHERE  student_id = :NEW.student_id;

      SELECT course_code INTO v_code
      FROM   courses
      WHERE  course_id = :NEW.course_id;
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         RETURN;
   END;

   -- R3: only Active students
   IF NVL(v_status, '?') != reg_constants_pkg.c_status_active THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
         'student ' || :NEW.student_id || ' is ' || NVL(v_status, 'without status'));
   END IF;

   -- R11: 500-level course needs GPA >= 3.0
   IF REGEXP_SUBSTR(v_code, '[0-9]') = reg_constants_pkg.c_advanced_level_digit
      AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_advanced THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
         'student ' || :NEW.student_id || ' has GPA ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'none')
         || ', ' || v_code || ' needs ' || TO_CHAR(reg_constants_pkg.c_min_gpa_advanced, 'FM0.0'));
   END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
-- FOLLOWS fixes the order of the two BEFORE-row INSERT triggers:
-- defaults and eligibility first, then the score.
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
   -- R6: the grade may not be changed on its own
   IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
         'enrollment ' || :OLD.enrollment_id || ' - update the score, the grade follows');
   END IF;

   IF INSERTING OR UPDATING('SCORE') THEN
      -- R5: range
      IF :NEW.score < reg_constants_pkg.c_score_min
         OR :NEW.score > reg_constants_pkg.c_score_max THEN
         trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
            'score ' || :NEW.score || ' is outside '
            || reg_constants_pkg.c_score_min || '-' || reg_constants_pkg.c_score_max);
      END IF;

      -- R5: round, and always derive the grade from the score (NULL -> NULL)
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
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
-- Counts ENROLLMENTS directly. reg_util_pkg.seats_left is NOT used here
-- because it reads COURSES, the table this row trigger is defined on
-- (that would raise ORA-04091, mutating table).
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

   ELSIF UPDATING('MAX_STUDENTS') THEN
      SELECT COUNT(*) INTO v_count
      FROM   enrollments
      WHERE  course_id = :OLD.course_id
      AND    status    = reg_constants_pkg.c_enrollment_active;

      IF :NEW.max_students < v_count THEN
         trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
            :OLD.course_code || ' has ' || v_count
            || ' Active enrollments, max_students cannot be ' || :NEW.max_students);
      END IF;
   END IF;
END trg_courses_protect;
/

-- Compilation check
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
ORDER  BY table_name, trigger_name;

SELECT object_name, status
FROM   user_objects
WHERE  object_type = 'TRIGGER'
ORDER  BY object_name;
