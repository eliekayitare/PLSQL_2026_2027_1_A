-- ============================================================
-- Database Development with PL/SQL
-- Assignment 6 (Project): Guarding the Registrar Data - Triggers
-- Phase 2 : Row-level validation triggers, BEFORE (25 pts)
-- Script  : 03_validation_triggers.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- No COMMIT or ROLLBACK inside any trigger. Every error goes through
-- trg_support_pkg.raise_error with a c_err_ constant.
-- The tests at the end change data on purpose and finish with
-- ROLLBACK, so the data is the same as before the script.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
-- Cleans first name, last name and e-mail by assigning to :NEW,
-- gives a missing status the value 'Active' and rejects an invalid
-- e-mail or status with c_err_invalid_student.
-- A missing e-mail (NULL) is accepted, because the column allows NULL.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
 v_at_pos PLS_INTEGER;
BEGIN
-- Cleaning
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));
    :NEW.status     := TRIM(:NEW.status);

-- Default status
IF :NEW.status IS NULL THEN
   :NEW.status := reg_constants_pkg.c_student_active;
END IF;

-- E-mail: an '@' that is not the first character and a '.' after it
-- with at least one character between them and one after the '.'
   IF :NEW.email IS NOT NULL THEN
      v_at_pos := INSTR(:NEW.email, '@');
   IF v_at_pos < 2
       OR INSTR(:NEW.email, '.', v_at_pos) <= v_at_pos + 1
       OR SUBSTR(:NEW.email, -1) = '.' THEN
       trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
       'e-mail ' || :NEW.email || ' is not valid');
END IF;
END IF;

-- Status must be one of the four allowed values
IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
'status ' || :NEW.status || ' is not allowed');
END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
-- Fills a missing date and status (R2), then looks up the student
-- and the course and rejects the insert when the student is not
-- Active (R3) or when the course is 500-level and the GPA is below
-- 3.0 (R11). The lookups use MAX so that an unknown student or course
-- gives NULL instead of NO_DATA_FOUND: the foreign keys reject
-- unknown values, this trigger does not repeat that check.
-- The trigger reads STUDENTS and COURSES, not ENROLLMENTS, so there is
-- no mutating-table problem.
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
       :NEW.status := reg_constants_pkg.c_enrollment_active;
END IF;

-- Look up the student and the course
SELECT MAX(status), MAX(gpa)
INTO   v_status, v_gpa
FROM   students
WHERE  student_id = :NEW.student_id;

SELECT MAX(course_code)
INTO v_code
FROM courses
WHERE  course_id = :NEW.course_id;

-- R3: only Active students (an unknown student has no status: the
-- foreign key will reject it)
 IF v_status IS NOT NULL
AND v_status <> reg_constants_pkg.c_student_active THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                    'student ' || :NEW.student_id || ' is ' || v_status);
END IF;

-- R11: 500-level courses need a GPA of at least 3.0
-- (the level is the first digit of the number in the course code)
IF v_code IS NOT NULL
AND SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1) = reg_constants_pkg.c_advanced_level_digit
AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    'student ' || :NEW.student_id || ' has GPA '
                                    || NVL(TO_CHAR(v_gpa, 'FM0.00', 'NLS_NUMERIC_CHARACTERS=''.,'''), 'none')
                                    || ', ' || v_code || ' needs '
                                    || TO_CHAR(reg_constants_pkg.c_min_gpa_500, 'FM0.0', 'NLS_NUMERIC_CHARACTERS=''.,'''));
END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
-- R6: a statement that sets the grade without setting the score is
-- rejected. R5: a score outside 0 to 100 is rejected, otherwise the
-- score is rounded to 0.5 and the grade is derived from it (NULL when
-- the score is NULL). FOLLOWS makes the order with the other BEFORE
-- row trigger fixed: trg_enrollments_before_insert first.
-- Note: UPDATING('SCORE') is TRUE when SCORE is in the SET list, even if
-- the value is the same. That is why UPDATE ... SET score = score
-- re-calculates the grade (test G1).
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
-- R6: grade changed on its own
IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                    'enrollment ' || :OLD.enrollment_id);
END IF;

-- R5: validate, round, derive the grade
IF INSERTING OR UPDATING('SCORE') THEN
IF :NEW.score IS NOT NULL
AND (:NEW.score < reg_constants_pkg.c_min_score
OR :NEW.score > reg_constants_pkg.c_max_score) THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                        'score ' || :NEW.score || ' is not between '
                                        || reg_constants_pkg.c_min_score || ' and '
                                        || reg_constants_pkg.c_max_score);
END IF;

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
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
-- DELETING: a course with any enrollment cannot be deleted (clear
-- message instead of ORA-02292). UPDATING: max_students cannot be set
-- below the number of Active enrollments. The trigger reads
-- ENROLLMENTS, not COURSES, so it is not mutating.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count PLS_INTEGER;
BEGIN
IF DELETING THEN
SELECT COUNT(*)
INTO   v_count
FROM   enrollments
WHERE  course_id = :OLD.course_id;

IF v_count > 0 THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
  :OLD.course_code || ' has ' || v_count
  || ' enrollment(s)');
END IF;

ELSIF UPDATING('MAX_STUDENTS') THEN
SELECT COUNT(*)
INTO   v_count
FROM   enrollments
WHERE  course_id = :NEW.course_id
AND status = reg_constants_pkg.c_enrollment_active;

IF :NEW.max_students < v_count THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
:NEW.course_code || ' has ' || v_count || ' Active enrollment(s), new limit is ' || :NEW.max_students);
END IF;
END IF;
END trg_courses_protect;
/

-- ============================================================
-- Compile check: all four triggers must be VALID and ENABLED
-- ============================================================
COLUMN trigger_name FORMAT A32
COLUMN table_name   FORMAT A12
COLUMN status       FORMAT A8
COLUMN name         FORMAT A32
COLUMN text         FORMAT A80

SELECT t.trigger_name, t.table_name, t.status AS enabled, o.status AS valid
FROM   user_triggers t
JOIN   user_objects  o ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
WHERE  t.trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                          'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
ORDER BY t.trigger_name;

SELECT name, type, line, text
FROM   user_errors
WHERE  name LIKE 'TRG_%';

-- ============================================================
-- Tests of Phase 2 (one inner block each). Everything is undone
-- by the ROLLBACK at the end.
-- ============================================================

-- T1 (R1): messy student -> clean student, status given by the trigger
DECLARE
    v_row students%ROWTYPE;
BEGIN
INSERT INTO students (student_id, first_name, last_name, email)
VALUES (9001, '  aLiCe ', ' o''NEILL', ' Alice.ONeill@Email.COM ');

SELECT * INTO v_row FROM students WHERE student_id = 9001;
 DBMS_OUTPUT.PUT_LINE('T1 | stored: ' || v_row.first_name || ' / ' || v_row.last_name
                         || ' / ' || v_row.email || ' / ' || v_row.status);
IF v_row.first_name = 'Alice' AND v_row.last_name = 'O''Neill'
AND v_row.email = 'alice.oneill@email.com' AND v_row.status = 'Active' THEN
 DBMS_OUTPUT.PUT_LINE('T1 | PASS');
ELSE
 DBMS_OUTPUT.PUT_LINE('T1 | FAIL | values are not clean');
END IF;
EXCEPTION
WHEN OTHERS THEN
 DBMS_OUTPUT.PUT_LINE('T1 | FAIL | ' || SQLERRM);
END;
/

-- T2 (R1): e-mail without '@'
BEGIN
INSERT INTO students (student_id, first_name, last_name, email)
VALUES (9002, 'Bad', 'Email', 'bad.email.com');
 DBMS_OUTPUT.PUT_LINE('T2 | FAIL | the insert was accepted');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
 DBMS_OUTPUT.PUT_LINE('T2 | PASS | ' || SQLERRM);
ELSE
 DBMS_OUTPUT.PUT_LINE('T2 | FAIL | ' || SQLERRM);
END IF;
END;
/

-- T3 (R1): e-mail with '@' but no '.' after it
BEGIN
INSERT INTO students (student_id, first_name, last_name, email)
VALUES (9002, 'Bad', 'Email', 'bad.name@localhost');
 DBMS_OUTPUT.PUT_LINE('T3 | FAIL | the insert was accepted');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
DBMS_OUTPUT.PUT_LINE('T3 | PASS | ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('T3 | FAIL | ' || SQLERRM);
END IF;
END;
/

-- T4 (R1): status that is not allowed
BEGIN
UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
DBMS_OUTPUT.PUT_LINE('T4 | FAIL | the update was accepted');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
DBMS_OUTPUT.PUT_LINE('T4 | PASS | ' || SQLERRM);
ELSE
DBMS_OUTPUT.PUT_LINE('T4 | FAIL | ' || SQLERRM);
END IF;
END;
/

-- T5 (R2): enrollment without date and status
DECLARE
v_date   DATE;
v_status enrollments.status%TYPE;
BEGIN
INSERT INTO enrollments (enrollment_id, student_id, course_id)
VALUES (enrollment_seq.NEXTVAL, 1010, 103);

SELECT enrollment_date, status
INTO   v_date, v_status
FROM   enrollments
WHERE  student_id = 1010 AND course_id = 103;

DBMS_OUTPUT.PUT_LINE('T5 | date ' || TO_CHAR(v_date, 'YYYY-MM-DD') || ', status ' || v_status);
IF TRUNC(v_date) = TRUNC(SYSDATE) AND v_status = 'Active' THEN
DBMS_OUTPUT.PUT_LINE('T5 | PASS');
ELSE
DBMS_OUTPUT.PUT_LINE('T5 | FAIL');
END IF;
EXCEPTION
WHEN OTHERS THEN
DBMS_OUTPUT.PUT_LINE('T5 | FAIL | ' || SQLERRM);
END;
/

-- T6 (R3): the student of T1 is Active, so make a second student with
-- status Inactive and try to enrol him
BEGIN
INSERT INTO students (student_id, first_name, last_name, email, status)
VALUES (9003, 'Ina', 'Ctive', 'ina.ctive@email.com', 'Inactive');

INSERT INTO enrollments (enrollment_id, student_id, course_id)
VALUES (enrollment_seq.NEXTVAL, 9003, 101);
DBMS_OUTPUT.PUT_LINE('T6 | FAIL | the insert was accepted');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
DBMS_OUTPUT.PUT_LINE('T6 | PASS | ' || SQLERRM);
ELSE
 DBMS_OUTPUT.PUT_LINE('T6 | FAIL | ' || SQLERRM);
END IF;
END;
/

-- T7 (R11): student 1016 (GPA 2.7) in a 500-level course
BEGIN
INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (enrollment_seq.NEXTVAL, 1016, 110);
   DBMS_OUTPUT.PUT_LINE('T7 | FAIL | the insert was accepted');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
 DBMS_OUTPUT.PUT_LINE('T7 | PASS | ' || SQLERRM);
ELSE
  DBMS_OUTPUT.PUT_LINE('T7 | FAIL | ' || SQLERRM);
END IF;
END;
/

-- T8 (R5): score 87.3 is stored as 87.5 with grade B
DECLARE
    v_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
BEGIN
    UPDATE enrollments SET score = 87.3 WHERE student_id = 1010 AND course_id = 103;

    SELECT score, grade INTO v_score, v_grade
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;

    DBMS_OUTPUT.PUT_LINE('T8 | stored score ' || TO_CHAR(v_score, 'FM990.0', 'NLS_NUMERIC_CHARACTERS=''.,''')
                         || ', grade ' || v_grade);
    IF v_score = 87.5 AND v_grade = 'B' THEN
        DBMS_OUTPUT.PUT_LINE('T8 | PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('T8 | FAIL');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('T8 | FAIL | ' || SQLERRM);
END;
/

-- T9 (R5): score above 100
BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('T9 | FAIL | the update was accepted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('T9 | PASS | ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('T9 | FAIL | ' || SQLERRM);
        END IF;
END;
/

-- T10 (R6): grade changed without the score
BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('T10 | FAIL | the update was accepted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('T10 | PASS | ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('T10 | FAIL | ' || SQLERRM);
        END IF;
END;
/

-- T11 (R9): delete a course that has enrollments
BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE('T11 | FAIL | the delete was accepted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('T11 | PASS | ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('T11 | FAIL | ' || SQLERRM);
        END IF;
END;
/

-- T12 (R9): max_students below the number of Active enrollments
-- (course 115 has 3 Active enrollments)
BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('T12 | FAIL | the update was accepted');
EXCEPTION
 WHEN OTHERS THEN
 IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
  DBMS_OUTPUT.PUT_LINE('T12 | PASS | ' || SQLERRM);
ELSE
  DBMS_OUTPUT.PUT_LINE('T12 | FAIL | ' || SQLERRM);
END IF;
END;
/

-- ============================================================
-- Undo all the test changes and prove it
-- ============================================================
ROLLBACK;

SELECT (SELECT COUNT(*) FROM students)    AS students,
(SELECT COUNT(*) FROM enrollments) AS enrollments,
(SELECT max_students FROM courses WHERE course_id = 115) AS course_115_seats
FROM   dual;
