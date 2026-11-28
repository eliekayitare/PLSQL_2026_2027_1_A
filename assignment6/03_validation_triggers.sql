-- ===========================================
-- SCRIPT : 03_validation_triggers.sql (Assignment 6, Phase 2)
-- Purpose: BEFORE row-level triggers that validate and correct data
-- Author : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===================== PART A: the four triggers =====================

-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : clean the names and e-mail, default the status, reject bad data
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));

  IF :NEW.status IS NULL THEN
    :NEW.status := reg_constants_pkg.c_student_active;
  ELSIF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'status ' || :NEW.status || ' is not allowed');
  END IF;

  -- a missing e-mail is allowed; a given one needs an '@' and a '.' after it
  IF :NEW.email IS NOT NULL
     AND (INSTR(:NEW.email, '@') = 0
          OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'e-mail ' || :NEW.email || ' is not valid');
  END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : default the date and status, check that the student may enroll
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
  v_found  BOOLEAN := TRUE;
BEGIN
  IF :NEW.enrollment_date IS NULL THEN
    :NEW.enrollment_date := SYSDATE;
  END IF;
  IF :NEW.status IS NULL THEN
    :NEW.status := reg_constants_pkg.c_enroll_active;
  END IF;

  BEGIN
    SELECT s.status, s.gpa, c.course_code
    INTO   v_status, v_gpa, v_code
    FROM   students s, courses c
    WHERE  s.student_id = :NEW.student_id
    AND    c.course_id  = :NEW.course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      v_found := FALSE;   -- unknown student or course: the foreign keys reject the row
  END;

  IF v_found THEN
    IF v_status IS NULL OR v_status <> reg_constants_pkg.c_student_active THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
          'student ' || :NEW.student_id || ' has status ' || NVL(v_status, 'NULL'));
    END IF;

    IF TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+')) >= reg_constants_pkg.c_advanced_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500_level THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
          v_code || ' needs a GPA of at least ' || reg_constants_pkg.c_min_gpa_500_level
          || ', the student has ' || NVL(TO_CHAR(v_gpa), 'none'));
    END IF;
  END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Purpose : validate and round the score, derive the grade from it
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
    -- the grade is only allowed to change together with the score
    IF NVL(:NEW.grade, '-') <> NVL(:OLD.grade, '-') THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
          'enrollment ' || :OLD.enrollment_id || ': change the score instead');
    END IF;

  ELSIF INSERTING OR UPDATING('SCORE') THEN
    IF :NEW.score IS NOT NULL THEN
      IF :NEW.score < reg_constants_pkg.c_score_min
         OR :NEW.score > reg_constants_pkg.c_score_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
            'score ' || :NEW.score || ' is not between ' || reg_constants_pkg.c_score_min
            || ' and ' || reg_constants_pkg.c_score_max);
      END IF;
      :NEW.score := reg_util_pkg.round_score(:NEW.score);
    END IF;
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  END IF;
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Purpose : protect courses that are in use and their capacity
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Irakoze Nicole Promesse | ID: 29185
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
    WHERE  course_id = :OLD.course_id
    AND    status    = reg_constants_pkg.c_enroll_active;

    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
          :OLD.course_code || ' has ' || v_count || ' Active enrollment(s), the new capacity is '
          || :NEW.max_students);
    END IF;
  END IF;
END trg_courses_protect;
/

SHOW ERRORS TRIGGER trg_students_validate
SHOW ERRORS TRIGGER trg_enrollments_before_insert
SHOW ERRORS TRIGGER trg_enrollments_score
SHOW ERRORS TRIGGER trg_courses_protect

COLUMN trigger_name     FORMAT A30
COLUMN table_name       FORMAT A12
COLUMN trigger_type     FORMAT A16
COLUMN triggering_event FORMAT A18
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER BY table_name, trigger_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'TRIGGER'
ORDER BY object_name;

-- ===================== PART B: tests of R1, R2, R3, R11 =====================
-- Plain SQL. Everything stays uncommitted and is undone by the ROLLBACK of part C.
COLUMN first_name FORMAT A12
COLUMN last_name  FORMAT A12
COLUMN email      FORMAT A24
COLUMN status     FORMAT A10

PROMPT === G2: student with untidy values, no status ===
INSERT INTO students (student_id, first_name, last_name, email)
VALUES ((SELECT MAX(student_id) + 1 FROM students), ' jane ', ' DOE', 'Jane.Doe@Email.com');

SELECT student_id, first_name, last_name, email, status
FROM   students
WHERE  student_id = (SELECT MAX(student_id) FROM students);

PROMPT === G3: e-mail without @ ===
BEGIN
  INSERT INTO students (student_id, first_name, last_name, email)
  VALUES ((SELECT MAX(student_id) + 1 FROM students), 'John', 'Roe', 'jane.doe-at-email');
  DBMS_OUTPUT.PUT_LINE('G3 FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G3 ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_invalid_student
                                       THEN 'PASS' ELSE 'FAIL' END || ' - ' || SQLERRM);
END;
/

PROMPT === G4: invalid status ===
BEGIN
  UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
  DBMS_OUTPUT.PUT_LINE('G4 FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G4 ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_invalid_student
                                       THEN 'PASS' ELSE 'FAIL' END || ' - ' || SQLERRM);
END;
/

PROMPT === G5: enrollment without date and status ===
INSERT INTO enrollments (enrollment_id, student_id, course_id)
VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1010, 103);

SELECT enrollment_id, student_id, course_id,
       TO_CHAR(enrollment_date, 'YYYY-MM-DD') AS enrollment_date, status
FROM   enrollments
WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);

PROMPT === G6: 500-level course, GPA too low ===
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1016, 110);
  DBMS_OUTPUT.PUT_LINE('G6 FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G6 ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_gpa_too_low
                                       THEN 'PASS' ELSE 'FAIL' END || ' - ' || SQLERRM);
END;
/

PROMPT === G8: student who is not Active ===
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1049, 105);
  DBMS_OUTPUT.PUT_LINE('G8 FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G8 ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_student_not_active
                                       THEN 'PASS' ELSE 'FAIL' END || ' - ' || SQLERRM);
END;
/

-- ===================== PART C: tests of R5, R6, R9, then ROLLBACK =====================
PROMPT === G12: score 87.3 on the enrollment of G5 ===
UPDATE enrollments SET score = 87.3
WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);

SELECT enrollment_id, score, grade
FROM   enrollments
WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);

PROMPT === G13: score outside 0 to 100 ===
BEGIN
  UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('G13 FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G13 ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_invalid_score
                                        THEN 'PASS' ELSE 'FAIL' END || ' - ' || SQLERRM);
END;
/

PROMPT === G14: grade changed on its own ===
BEGIN
  UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('G14 FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G14 ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_grade_change
                                        THEN 'PASS' ELSE 'FAIL' END || ' - ' || SQLERRM);
END;
/

PROMPT === G1: rewrite every score, the grades are recalculated ===
UPDATE enrollments SET score = score WHERE score IS NOT NULL;

SELECT COUNT(*) AS grade_mismatches
FROM   enrollments
WHERE  score IS NOT NULL
AND    NVL(grade, '-') <> CASE
                            WHEN score >= 90 THEN 'A'
                            WHEN score >= 80 THEN 'B'
                            WHEN score >= 70 THEN 'C'
                            WHEN score >= 60 THEN 'D'
                            ELSE 'F'
                          END;

PROMPT === G9, G11, G15: protecting courses ===
UPDATE courses SET max_students = 3 WHERE course_id = 115;

BEGIN
  UPDATE courses SET max_students = 2 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('G11 FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G11 ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_capacity_too_low
                                        THEN 'PASS' ELSE 'FAIL' END || ' - ' || SQLERRM);
END;
/

BEGIN
  DELETE FROM courses WHERE course_id = 101;
  DBMS_OUTPUT.PUT_LINE('G15 FAIL - no error');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G15 ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_course_in_use
                                        THEN 'PASS' ELSE 'FAIL' END || ' - ' || SQLERRM);
END;
/

ROLLBACK;

PROMPT === After ROLLBACK: the data is back ===
SELECT (SELECT COUNT(*) FROM enrollments) AS enrollments,
       (SELECT COUNT(*) FROM students)    AS students,
       (SELECT max_students FROM courses WHERE course_id = 115) AS course_115_seats,
       (SELECT status FROM students WHERE student_id = 1049)    AS student_1049_status
FROM   dual;