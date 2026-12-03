-- =====================================================================
-- INSY 8311 - Assignment 5 : Registrar Module 2.0 (Packages)
-- Script  : 03_reg_util_pkg.sql   (Phase 2)
-- Author  : Umubyeyi Alida | ID: 26459
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only helper functions (callable from SQL)
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Uses    : reg_constants_pkg
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
--
-- OVERLOADING - how Oracle chooses the version
--   Oracle picks the version whose formal parameters match the actual
--   arguments in NUMBER of parameters and in data-type FAMILY:
--     student_name(1001)              -> 1 NUMBER     -> version 1
--     student_name('alice','johnson') -> 2 VARCHAR2s  -> version 2
--     seats_left(103)                 -> NUMBER       -> version 1
--     seats_left('CS202')             -> VARCHAR2     -> version 2
--   Two versions that both take a single NUMBER (even with different
--   parameter names, or NUMBER vs INTEGER, which are in the same family)
--   cannot be told apart from a call such as seats_left(103). The
--   package spec may compile, but every such call fails with
--   PLS-00307 "too many declarations of ... match this call".
--   (A different return type alone is not enough either.)
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg
IS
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

CREATE OR REPLACE PACKAGE BODY reg_util_pkg
IS
   -- -------------------------------------------
   -- letter_grade
   -- Purpose : score -> letter grade
   -- Params  : p_score IN NUMBER
   -- Returns : 'A'..'F', NULL for a NULL score
   -- Rules   : R6
   -- -------------------------------------------
   FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2
   IS
   BEGIN
      IF p_score IS NULL THEN
         RETURN NULL;
      END IF;

      RETURN CASE
                WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
                WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
                WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
                WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
                ELSE 'F'
             END;
   END letter_grade;

   -- -------------------------------------------
   -- round_score
   -- Purpose : rounds to the nearest step (0.5): 87.3 -> 87.5
   -- Params  : p_score IN NUMBER
   -- Returns : rounded score, NULL for NULL
   -- Rules   : R5
   -- -------------------------------------------
   FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER
   IS
   BEGIN
      RETURN ROUND(p_score / reg_constants_pkg.c_round_step)
             * reg_constants_pkg.c_round_step;
   END round_score;

   -- -------------------------------------------
   -- student_name (version 2)
   -- Purpose : builds 'First Last' from two parts, trimmed, proper case
   -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
   -- Returns : VARCHAR2
   -- Rules   : -
   -- -------------------------------------------
   FUNCTION student_name (p_first_name IN VARCHAR2,
                          p_last_name  IN VARCHAR2) RETURN VARCHAR2
   IS
   BEGIN
      RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
   END student_name;

   -- -------------------------------------------
   -- student_name (version 1)
   -- Purpose : full name of a student by ID (formats with version 2)
   -- Params  : p_student_id IN NUMBER
   -- Returns : VARCHAR2, or 'Unknown student'
   -- Rules   : -
   -- -------------------------------------------
   FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2
   IS
      v_first students.first_name%TYPE;
      v_last  students.last_name%TYPE;
   BEGIN
      SELECT first_name, last_name
      INTO   v_first, v_last
      FROM   students
      WHERE  student_id = p_student_id;

      RETURN student_name(v_first, v_last);
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         RETURN 'Unknown student';
   END student_name;

   -- -------------------------------------------
   -- seats_left (version 1)
   -- Purpose : max_students minus Active enrollments
   -- Params  : p_course_id IN NUMBER
   -- Returns : NUMBER, NULL if the course does not exist
   -- Rules   : R3
   -- -------------------------------------------
   FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER
   IS
      v_max     courses.max_students%TYPE;
      v_active  NUMBER;
   BEGIN
      SELECT max_students
      INTO   v_max
      FROM   courses
      WHERE  course_id = p_course_id;

      SELECT COUNT(*)
      INTO   v_active
      FROM   enrollments
      WHERE  course_id = p_course_id
      AND    status    = reg_constants_pkg.c_enrollment_active;

      RETURN v_max - v_active;
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         RETURN NULL;
   END seats_left;

   -- -------------------------------------------
   -- seats_left (version 2)
   -- Purpose : same as version 1, course found by its code
   --           (calls version 1, no repeated calculation)
   -- Params  : p_course_code IN VARCHAR2   e.g. 'CS202'
   -- Returns : NUMBER, NULL if the code does not exist
   -- Rules   : R3
   -- -------------------------------------------
   FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER
   IS
      v_course_id courses.course_id%TYPE;
   BEGIN
      SELECT course_id
      INTO   v_course_id
      FROM   courses
      WHERE  course_code = UPPER(TRIM(p_course_code));

      RETURN seats_left(v_course_id);
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         RETURN NULL;
   END seats_left;

   -- -------------------------------------------
   -- format_rwf
   -- Purpose : formats an amount as 'RWF 1,500,000'
   -- Params  : p_amount IN NUMBER
   -- Returns : VARCHAR2, NULL for NULL
   -- Rules   : R10 (presentation)
   -- -------------------------------------------
   FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2
   IS
   BEGIN
      IF p_amount IS NULL THEN
         RETURN NULL;
      END IF;
      RETURN reg_constants_pkg.c_currency || ' '
             || TO_CHAR(p_amount, 'FM999,999,999,990');
   END format_rwf;
END reg_util_pkg;
/

-- Compilation check
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_UTIL_PKG'
ORDER  BY object_type;

-- Proof: every function (and both versions of the overloaded ones)
-- called inside one SELECT on real rows
SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)              AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id)                 AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)               AS seats_by_code,
       e.score,
       reg_util_pkg.round_score(e.score + 0.3)              AS score_plus_03_rounded,
       reg_util_pkg.letter_grade(e.score)                   AS letter_grade,
       -- A plain SQL statement cannot read a package CONSTANT (only
       -- packaged functions): reg_constants_pkg.c_tuition_per_credit here
       -- raises ORA-06553 / PLS-221. Inside PL/SQL it works normally.
       reg_util_pkg.format_rwf(c.credits * 150000)          AS course_fee
FROM   enrollments e
       JOIN students s ON s.student_id = e.student_id
       JOIN courses  c ON c.course_id  = e.course_id
WHERE  e.enrollment_id <= 10
ORDER  BY e.enrollment_id;

-- Edge cases
SELECT reg_util_pkg.letter_grade(NULL)              AS grade_null,
       reg_util_pkg.round_score(87.3)               AS r_873,
       reg_util_pkg.round_score(91.2)               AS r_912,
       reg_util_pkg.student_name(9999)              AS name_9999,
       reg_util_pkg.student_name('  jane ', 'DOE ') AS name_parts,
       reg_util_pkg.seats_left(999)                 AS seats_999,
       reg_util_pkg.seats_left('XX999')             AS seats_xx999,
       reg_util_pkg.format_rwf(1500000)             AS rwf
FROM   dual;