/* ============================================================================
   ASSIGNMENT 5 - REGISTRAR MODULE 2.0 (PACKAGES)
   Script  : 03_reg_util_pkg.sql   (Phase 2 - shared functions, overloading)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared, read-only helper functions (usable inside SELECT)
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Uses    : reg_constants_pkg
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
--
-- How Oracle picks an overloaded version:
--   The compiler compares the call with every version of the same name and
--   chooses the one whose formal parameters match the actual arguments in
--   NUMBER, ORDER and DATA TYPE FAMILY. student_name(1001) has one numeric
--   argument -> version 1; student_name('ana', 'lee') has two character
--   arguments -> version 2. seats_left(103) -> NUMBER version,
--   seats_left('CS202') -> VARCHAR2 version.
--   Two versions that both take a single NUMBER parameter would not work:
--   the calls would look identical, so Oracle could not choose. Versions
--   whose parameters differ only by name, or only by a type of the same
--   family (NUMBER vs INTEGER), give PLS-00307 "too many declarations"
--   when they are called.
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg
IS
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;

  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2;

  FUNCTION seats_left (p_course_id   IN NUMBER)   RETURN NUMBER;
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER;

  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg
IS
  -- -------------------------------------------------------------------------
  -- letter_grade
  -- Purpose : score -> letter grade
  -- Params  : p_score IN NUMBER
  -- Returns : 'A'-'F', NULL for a NULL score
  -- Rules   : R6
  -- -------------------------------------------------------------------------
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2
  IS
  BEGIN
    RETURN CASE
             WHEN p_score IS NULL                          THEN NULL
             WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN reg_constants_pkg.c_grade_a
             WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN reg_constants_pkg.c_grade_b
             WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN reg_constants_pkg.c_grade_c
             WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN reg_constants_pkg.c_grade_d
             ELSE                                               reg_constants_pkg.c_grade_f
           END;
  END letter_grade;

  -- -------------------------------------------------------------------------
  -- round_score
  -- Purpose : rounds a score to the nearest step (0.5)
  -- Params  : p_score IN NUMBER
  -- Returns : NUMBER, e.g. 87.3 -> 87.5
  -- Rules   : R5
  -- -------------------------------------------------------------------------
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER
  IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
           * reg_constants_pkg.c_score_step;
  END round_score;

  -- -------------------------------------------------------------------------
  -- student_name (version 2)
  -- Purpose : builds a name from its parts, trimmed and in proper case
  -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
  -- Returns : VARCHAR2 'First Last'
  -- -------------------------------------------------------------------------
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2
  IS
  BEGIN
    RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
  END student_name;

  -- -------------------------------------------------------------------------
  -- student_name (version 1)
  -- Purpose : full name of a student by ID (reuses version 2 for formatting)
  -- Params  : p_student_id IN NUMBER
  -- Returns : VARCHAR2 name, or 'Unknown student'
  -- -------------------------------------------------------------------------
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2
  IS
    v_first students.first_name%TYPE;
    v_last  students.last_name%TYPE;
  BEGIN
    SELECT first_name, last_name
      INTO v_first, v_last
      FROM students
     WHERE student_id = p_student_id;

    RETURN student_name(v_first, v_last);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'Unknown student';
  END student_name;

  -- -------------------------------------------------------------------------
  -- seats_left (version 1)
  -- Purpose : free seats in a course
  -- Params  : p_course_id IN NUMBER
  -- Returns : max_students - Active enrollments; NULL if no such course
  -- Rules   : R3
  -- -------------------------------------------------------------------------
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER
  IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
  BEGIN
    SELECT max_students
      INTO v_max
      FROM courses
     WHERE course_id = p_course_id;

    SELECT COUNT(*)
      INTO v_active
      FROM enrollments
     WHERE course_id = p_course_id
       AND status    = reg_constants_pkg.c_enroll_active;

    RETURN v_max - v_active;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -------------------------------------------------------------------------
  -- seats_left (version 2)
  -- Purpose : free seats, course found by its code; calls version 1
  -- Params  : p_course_code IN VARCHAR2 (case and spaces ignored)
  -- Returns : NUMBER, NULL if no such course
  -- Rules   : R3
  -- -------------------------------------------------------------------------
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER
  IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id
      INTO v_course_id
      FROM courses
     WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

    RETURN seats_left(v_course_id);   -- no repeated calculation
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -------------------------------------------------------------------------
  -- format_rwf
  -- Purpose : formats an amount as money text
  -- Params  : p_amount IN NUMBER
  -- Returns : VARCHAR2, e.g. 'RWF 1,500,000'; NULL for NULL
  -- Rules   : R10 (currency)
  -- -------------------------------------------------------------------------
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2
  IS
  BEGIN
    IF p_amount IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN reg_constants_pkg.c_currency || ' '
           || TO_CHAR(ROUND(p_amount), 'FM999,999,999,999,990');
  END format_rwf;
END reg_util_pkg;
/

SHOW ERRORS

-- ============================================================================
-- Proof: every function works inside a SELECT, on real rows
-- ============================================================================
COLUMN name_by_id    FORMAT A18
COLUMN name_by_parts FORMAT A18
COLUMN grade         FORMAT A5
COLUMN tuition_text  FORMAT A16

SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)               AS name_by_id,
       reg_util_pkg.student_name(UPPER(s.first_name) || '  ',
                                 LOWER(s.last_name))          AS name_by_parts,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id)                  AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                AS seats_by_code,
       e.score,
       reg_util_pkg.round_score(e.score)                     AS rounded,
       reg_util_pkg.letter_grade(e.score)                    AS grade,
       reg_util_pkg.format_rwf(c.credits * 150000)          AS tuition_text
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses  c ON c.course_id  = e.course_id
 WHERE e.enrollment_id <= 10
 ORDER BY e.enrollment_id;

-- Edge cases
COLUMN unknown FORMAT A16
COLUMN r873    FORMAT 990.0
COLUMN null_grade FORMAT A10
COLUMN rwf        FORMAT A16
SELECT reg_util_pkg.student_name(9999)        AS unknown,
       reg_util_pkg.seats_left(999)           AS seats_999,
       reg_util_pkg.seats_left('XX999')       AS seats_xx999,
       reg_util_pkg.round_score(87.3)         AS r873,
       reg_util_pkg.letter_grade(NULL)        AS null_grade,
       reg_util_pkg.format_rwf(1500000)       AS rwf
  FROM dual;
