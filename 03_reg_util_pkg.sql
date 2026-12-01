-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared helper functions of the Registrar Module.
--           None of them changes data, so all can be used in a SELECT.
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Rules   : R3, R5, R6
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- How Oracle knows which version of student_name or seats_left to run:
-- the overloaded routines have the same name but different parameter lists.
-- At compile time Oracle compares the number, the order and the DATATYPE FAMILY
-- of the arguments of the call with each version. student_name(1001) matches the
-- NUMBER version, student_name('Alice', 'Johnson') matches the two-VARCHAR2 version,
-- seats_left(103) matches the NUMBER version and seats_left('CS202') the VARCHAR2 one.
-- Two versions that both take a single NUMBER parameter would not work: their
-- signatures would be identical, so Oracle could not tell which one a call such as
-- seats_left(103) means. It would raise PLS-00307 (too many declarations match).
-- Different parameter NAMES or a different RETURN type do not help, because they are
-- not part of the signature used to choose the routine.

CREATE OR REPLACE PACKAGE reg_util_pkg IS

  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;

  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2;

  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER;
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER;

  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

  -- ---------------------------------------------
  -- FUNCTION letter_grade
  -- Purpose : converts a score to a letter grade; NULL for a NULL score
  -- Params  : p_score IN NUMBER
  -- Rules   : R6 (boundaries come from reg_constants_pkg)
  -- ---------------------------------------------
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_score IS NULL                           THEN NULL
             WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- ---------------------------------------------
  -- FUNCTION round_score
  -- Purpose : rounds a score to the nearest step (0.5)
  -- Params  : p_score IN NUMBER
  -- Rules   : R5 (the step comes from reg_constants_pkg)
  -- ---------------------------------------------
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
           * reg_constants_pkg.c_score_step;      -- 87.3 / 0.5 = 174.6 -> 175 -> 87.5
  END round_score;

  -- ---------------------------------------------
  -- FUNCTION student_name (version 1)
  -- Purpose : first and last name of a student found by ID
  -- Params  : p_student_id IN NUMBER
  -- Returns : name, or 'Unknown student'
  -- ---------------------------------------------
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
    v_name VARCHAR2(101);
  BEGIN
    SELECT first_name || ' ' || last_name
    INTO   v_name
    FROM   students
    WHERE  student_id = p_student_id;
    RETURN v_name;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'Unknown student';
  END student_name;

  -- ---------------------------------------------
  -- FUNCTION student_name (version 2)
  -- Purpose : the same kind of name built from two text parts,
  --           trimmed and in proper case
  -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
  -- ---------------------------------------------
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
  END student_name;

  -- ---------------------------------------------
  -- FUNCTION seats_left (version 1)
  -- Purpose : max_students minus the number of Active enrollments
  -- Params  : p_course_id IN NUMBER
  -- Returns : NUMBER, NULL if the course does not exist
  -- Rules   : R3
  -- ---------------------------------------------
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
  BEGIN
    SELECT max_students INTO v_max
    FROM   courses
    WHERE  course_id = p_course_id;

    SELECT COUNT(*) INTO v_active
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status    = reg_constants_pkg.c_enrollment_active;

    RETURN v_max - v_active;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- ---------------------------------------------
  -- FUNCTION seats_left (version 2)
  -- Purpose : the same result, found by course code. It finds the
  --           course_id and calls version 1 (the calculation exists once).
  -- Params  : p_course_code IN VARCHAR2
  -- Returns : NUMBER, NULL if the code does not exist
  -- Rules   : R3
  -- ---------------------------------------------
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id INTO v_course_id
    FROM   courses
    WHERE  course_code = p_course_code;
    RETURN seats_left(v_course_id);              -- v_course_id is a NUMBER: version 1
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- ---------------------------------------------
  -- FUNCTION format_rwf
  -- Purpose : amount as text, e.g. 'RWF 1,500,000'
  -- Params  : p_amount IN NUMBER
  -- ---------------------------------------------
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,990',
                             'NLS_NUMERIC_CHARACTERS=''.,''');
  END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS

-- ===== Proof: every function used inside one SELECT, on real rows =====
-- (rows come from STUDENTS, ENROLLMENTS and COURSES; the 2nd version of each
--  overloaded function is called with the matching course code / name parts)
COLUMN name1 FORMAT a20
COLUMN name2 FORMAT a20
SELECT e.enrollment_id,
       e.score,
       reg_util_pkg.letter_grade(e.score)                          AS letter,
       reg_util_pkg.round_score(e.score + 0.3)                     AS rounded,
       reg_util_pkg.student_name(s.student_id)                     AS name1,
       reg_util_pkg.student_name(s.first_name, s.last_name)        AS name2,
       reg_util_pkg.seats_left(c.course_id)                        AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                      AS seats_by_code,
       reg_util_pkg.format_rwf(e.enrollment_id * 1500000)          AS amount_text
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.enrollment_id <= 8
ORDER BY e.enrollment_id;

-- Edge cases
SELECT reg_util_pkg.letter_grade(NULL)            AS null_letter,
       reg_util_pkg.student_name(9999)            AS unknown_student,
       reg_util_pkg.student_name('  aLICE ', 'jOHNSON') AS trimmed_name,
       reg_util_pkg.seats_left(999)               AS missing_id,
       reg_util_pkg.seats_left('XX999')           AS missing_code,
       reg_util_pkg.round_score(87.3)             AS round_87_3
FROM   dual;
