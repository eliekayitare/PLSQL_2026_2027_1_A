-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared side-effect-free functions (R5, R6, lookups)
-- Public  : letter_grade (NUMBER), round_score (NUMBER),
--           student_name (NUMBER), student_name (VARCHAR2, VARCHAR2),
--           seats_left (NUMBER), seats_left (VARCHAR2),
--           format_rwf (NUMBER)
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg IS
  FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2;
  FUNCTION round_score(p_score NUMBER) RETURN NUMBER;
  FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2;
  FUNCTION student_name(p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2;
  FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER;
  FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER;
  FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

  FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    ELSIF p_score >= reg_constants_pkg.c_grade_a_min THEN RETURN 'A';
    ELSIF p_score >= reg_constants_pkg.c_grade_b_min THEN RETURN 'B';
    ELSIF p_score >= reg_constants_pkg.c_grade_c_min THEN RETURN 'C';
    ELSIF p_score >= reg_constants_pkg.c_grade_d_min THEN RETURN 'D';
    ELSE RETURN 'F';
    END IF;
  END letter_grade;

  FUNCTION round_score(p_score NUMBER) RETURN NUMBER IS
  BEGIN
    IF p_score IS NULL THEN RETURN NULL; END IF;
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step) * reg_constants_pkg.c_score_step;
  END round_score;

  FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2 IS
    v_first VARCHAR2(100); v_last VARCHAR2(100);
  BEGIN
    BEGIN
      SELECT first_name, last_name INTO v_first, v_last
        FROM students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
    END;
    RETURN student_name(v_first, v_last);
  END student_name;

  FUNCTION student_name(p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name) || ' ' || TRIM(p_last_name));
  END student_name;

  FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER IS
    v_max NUMBER; v_used NUMBER;
  BEGIN
    BEGIN
      SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
    END;
    SELECT COUNT(*) INTO v_used FROM enrollments
     WHERE course_id = p_course_id AND status = reg_constants_pkg.c_status_active;
    RETURN v_max - v_used;
  END seats_left;

  FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER IS
    v_id NUMBER;
  BEGIN
    BEGIN
      SELECT course_id INTO v_id FROM courses
       WHERE UPPER(course_code) = UPPER(p_course_code);
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
    END;
    RETURN seats_left(v_id);
  END seats_left;

  FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'RWF ' || TO_CHAR(NVL(p_amount,0), 'FM999G999G999G999G999');
  END format_rwf;

END reg_util_pkg;
/