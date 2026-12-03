-- ============================================================
-- 03_reg_util_pkg.sql (Phase 2: Shared Functions & Overloading)
-- AUCA Course: INSY 8311
-- NAMES:Inema Marie Merveille     ID:29137
-- ============================================================

SET SERVEROUTPUT ON;

-- PACKAGE: reg_util_pkg
-- Purpose: Pure helper functions usable in SQL (R3, R5, R6, R10)
-- Public: letter_grade, round_score, student_name (2 versions),
--         seats_left (2 versions), format_rwf

CREATE OR REPLACE PACKAGE reg_util_pkg AS

  FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

  FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

  FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

  FUNCTION student_name(p_first_name IN VARCHAR2,
                        p_last_name  IN VARCHAR2) RETURN VARCHAR2;

  FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

  FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

  FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

-- PACKAGE BODY: reg_util_pkg
-- Overloading note: Oracle resolves overloaded calls by parameter
-- count and data-type family:
--   * student_name(NUMBER) vs student_name(VARCHAR2, VARCHAR2) differs
--     in parameter count (1 vs 2) and type.
--   * seats_left(NUMBER) vs seats_left(VARCHAR2) differs in type.
-- Two versions both taking a single NUMBER would fail with
-- PLS-00307 because Oracle cannot tell them apart by type.

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -- Function: letter_grade | Params: p_score IN | Rule: R6
  FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    END IF;

    CASE
      WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN
        RETURN reg_constants_pkg.c_grade_a;
      WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN
        RETURN reg_constants_pkg.c_grade_b;
      WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN
        RETURN reg_constants_pkg.c_grade_c;
      WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN
        RETURN reg_constants_pkg.c_grade_d;
      ELSE
        RETURN reg_constants_pkg.c_grade_f;
    END CASE;
  END letter_grade;

  -- Function: round_score | Params: p_score IN | Rule: R5
  FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    v_step NUMBER := reg_constants_pkg.c_score_round_step;
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    END IF;

    RETURN ROUND(p_score / v_step) * v_step;
  END round_score;

  -- Function: student_name (v1 by ID) | Params: p_student_id IN
  FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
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

  -- Function: student_name (v2 by names) | Params: p_first_name, p_last_name
  FUNCTION student_name(p_first_name IN VARCHAR2,
                        p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name) || ' ' || TRIM(p_last_name));
  END student_name;

  -- Function: seats_left (v1 by course_id) | Params: p_course_id IN | Rule: R3
  FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
    v_max_students courses.max_students%TYPE;
    v_active_count NUMBER;
  BEGIN
    SELECT max_students
    INTO   v_max_students
    FROM   courses
    WHERE  course_id = p_course_id;

    SELECT COUNT(*)
    INTO   v_active_count
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status    = reg_constants_pkg.c_status_active;

    RETURN v_max_students - v_active_count;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- Function: seats_left (v2 by course_code) | Params: p_course_code IN | Rule: R3
  FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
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

  -- Function: format_rwf | Params: p_amount IN | Rule: R10
  FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN
      RETURN 'RWF 0';
    END IF;

    RETURN 'RWF ' || TRIM(TO_CHAR(p_amount, 'FM999,999,999,990'));
  END format_rwf;

END reg_util_pkg;
/

-- Verify all 7 functions inside a SELECT query
SELECT
    s.student_id,
    reg_util_pkg.student_name(s.student_id)                      AS name_by_id,
    reg_util_pkg.student_name(s.first_name, s.last_name)         AS name_by_parts,
    c.course_code,
    reg_util_pkg.seats_left(c.course_id)                         AS seats_by_id,
    reg_util_pkg.seats_left(c.course_code)                       AS seats_by_code,
    e.score                                                      AS raw_score,
    reg_util_pkg.round_score(e.score)                            AS rounded_score,
    reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS grade,
    reg_util_pkg.format_rwf(
      c.credits * reg_constants_pkg.c_tuition_per_credit
    )                                                            AS course_fee
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
JOIN courses c     ON c.course_id  = e.course_id
WHERE ROWNUM <= 5;


