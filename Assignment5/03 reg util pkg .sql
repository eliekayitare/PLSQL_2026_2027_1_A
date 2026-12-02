-- ============================================================
-- Phase 2 : reg_util_pkg (shared, read-only, SQL-callable functions)
-- ============================================================
-- ============================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared helper functions (no data changes, usable in SELECT)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : MUGISHA DAVID ID: 28351
-- ============================================
CREATE OR REPLACE PACKAGE reg_util_pkg AS
  FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;

  FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;

  FUNCTION seats_left(p_course_id   IN NUMBER)   RETURN NUMBER;
  FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

  FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

-- Overloading: Oracle picks the version at compile time from the number and the
-- data type family of the actual arguments. student_name(NUMBER) vs
-- student_name(VARCHAR2, VARCHAR2) differ in parameter count; seats_left(NUMBER)
-- vs seats_left(VARCHAR2) differ in type family. Two versions that both take ONE
-- NUMBER would have identical signatures, so the call would be ambiguous and
-- the compiler cannot (and does not) allow it.
CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -- letter_grade | IN p_score | R6 | NULL score -> NULL
  FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_score IS NULL                          THEN NULL
             WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- round_score | IN p_score | R5 | nearest rounding step
  FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step) * reg_constants_pkg.c_score_step;
  END round_score;

  -- student_name (v1) | IN p_student_id
  FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
    v_name VARCHAR2(200);
  BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
    FROM   students WHERE student_id = p_student_id;
    RETURN v_name;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
  END student_name;

  -- student_name (v2) | IN p_first_name, p_last_name
  FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
  END student_name;

  -- seats_left (v1) | IN p_course_id | R3 | NULL when the course does not exist
  FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
    v_left NUMBER;
  BEGIN
    SELECT c.max_students - COUNT(e.enrollment_id) INTO v_left
    FROM   courses c
    LEFT JOIN enrollments e ON e.course_id = c.course_id
                           AND e.status = reg_constants_pkg.c_enrollment_active
    WHERE  c.course_id = p_course_id
    GROUP  BY c.max_students;
    RETURN v_left;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END seats_left;

  -- seats_left (v2) | IN p_course_code | finds the id, then calls v1
  FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
    v_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id INTO v_id FROM courses WHERE course_code = p_course_code;
    RETURN seats_left(v_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END seats_left;

  -- format_rwf | IN p_amount | e.g. 'RWF 1,500,000'
  FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN RETURN NULL; END IF;
    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,999,990',
                             'NLS_NUMERIC_CHARACTERS=''.,''');
  END format_rwf;
END reg_util_pkg;
/

-- One query calling every function on real rows
SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)               AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)  AS name_by_parts,
       e.score,
       reg_util_pkg.round_score(e.score)                     AS rounded,
       reg_util_pkg.letter_grade(e.score)                    AS letter,
       reg_util_pkg.seats_left(c.course_id)                  AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)           AS course_price
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  ROWNUM <= 10;