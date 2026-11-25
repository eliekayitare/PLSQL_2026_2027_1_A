-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared helper functions (grades, scores, names, seats, money)
--           None of them changes data, so all can be used inside SELECT.
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Uses    : reg_constants_pkg
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON
SET LINESIZE 220
SET PAGESIZE 50

CREATE OR REPLACE PACKAGE reg_util_pkg AS

  -- Overloading: Oracle chooses the version at compile time from the number
  -- of arguments and the data type family of each argument in the call.
  -- student_name(NUMBER) and student_name(VARCHAR2, VARCHAR2) differ in the
  -- number of parameters; seats_left(NUMBER) and seats_left(VARCHAR2) differ
  -- in the type of the parameter. Two versions that both take a single NUMBER
  -- would have the same signature: parameter names do not count, so a call
  -- such as seats_left(103) could match both and Oracle cannot choose. The
  -- compiler rejects such a pair with a PLS error.

  FUNCTION letter_grade  (p_score IN NUMBER) RETURN VARCHAR2;
  FUNCTION round_score   (p_score IN NUMBER) RETURN NUMBER;

  FUNCTION student_name  (p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name  (p_first_name IN VARCHAR2,
                          p_last_name  IN VARCHAR2) RETURN VARCHAR2;

  FUNCTION seats_left    (p_course_id   IN NUMBER)   RETURN NUMBER;
  FUNCTION seats_left    (p_course_code IN VARCHAR2) RETURN NUMBER;

  FUNCTION format_rwf    (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -- letter_grade: letter grade of a score (R6); NULL for a NULL score.
  -- Parameters: p_score IN NUMBER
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

  -- round_score: score rounded to the nearest rounding step (R5).
  -- Parameters: p_score IN NUMBER
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
           * reg_constants_pkg.c_score_step;
  END round_score;

  -- student_name (version 1): first and last name of a student, or
  -- 'Unknown student' when the id does not exist.
  -- Parameters: p_student_id IN NUMBER
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
    v_name VARCHAR2(200);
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

  -- student_name (version 2): name built from two parts, trimmed, proper case.
  -- Parameters: p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
  END student_name;

  -- seats_left (version 1): max_students minus Active enrollments (R3);
  -- NULL when the course does not exist.
  -- Parameters: p_course_id IN NUMBER
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
    v_left NUMBER;
  BEGIN
    SELECT c.max_students
           - (SELECT COUNT(*)
              FROM   enrollments e
              WHERE  e.course_id = c.course_id
              AND    e.status    = reg_constants_pkg.c_enroll_active)
    INTO   v_left
    FROM   courses c
    WHERE  c.course_id = p_course_id;
    RETURN v_left;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- seats_left (version 2): same result, found by course code. It finds the
  -- course id and calls version 1; NULL when the code does not exist.
  -- Parameters: p_course_code IN VARCHAR2
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id
    INTO   v_course_id
    FROM   courses
    WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));
    RETURN seats_left(v_course_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- format_rwf: amount as text, for example 'RWF 1,500,000'.
  -- Parameters: p_amount IN NUMBER
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN 'RWF ' || TO_CHAR(ROUND(p_amount), 'FM999,999,999,999,999,990');
  END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg
SHOW ERRORS PACKAGE BODY reg_util_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_UTIL_PKG'
ORDER BY object_type;

COLUMN name_by_id    FORMAT A16
COLUMN name_by_parts FORMAT A16
COLUMN course_code   FORMAT A8
COLUMN fee           FORMAT A14

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)                 AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)    AS name_by_parts,
       c.course_code,
       e.score,
       reg_util_pkg.round_score(e.score)                       AS rounded,
       reg_util_pkg.letter_grade(e.score)                      AS grade,
       reg_util_pkg.seats_left(c.course_id)                    AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                  AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)             AS fee
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER BY e.score DESC NULLS FIRST, e.enrollment_id
FETCH FIRST 8 ROWS ONLY;

COLUMN unknown_id   FORMAT A16
COLUMN proper_case  FORMAT A12
COLUMN grades       FORMAT A8
COLUMN rwf          FORMAT A16

SELECT reg_util_pkg.student_name(9999)                              AS unknown_id,
       reg_util_pkg.student_name('  jOhN ', ' smITH  ')             AS proper_case,
       NVL(TO_CHAR(reg_util_pkg.seats_left(999)), 'NULL')           AS bad_id,
       NVL(TO_CHAR(reg_util_pkg.seats_left('XX999')), 'NULL')       AS bad_code,
       NVL(reg_util_pkg.letter_grade(NULL), 'NULL')                 AS null_score,
       reg_util_pkg.letter_grade(95) || reg_util_pkg.letter_grade(85)
         || reg_util_pkg.letter_grade(75) || reg_util_pkg.letter_grade(65)
         || reg_util_pkg.letter_grade(55)                           AS grades,
       reg_util_pkg.round_score(87.3)                               AS r_873,
       reg_util_pkg.round_score(87.2)                               AS r_872,
       reg_util_pkg.format_rwf(1500000)                             AS rwf
FROM   dual;