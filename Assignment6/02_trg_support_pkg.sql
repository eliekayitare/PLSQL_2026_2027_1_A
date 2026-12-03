-- ============================================================
-- FILE : 02_trg_support_pkg.sql
-- Phase : Phase 1 - trg_support_pkg, Error Codes and Maintenance Mode
-- Author: Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS
  c_err_invalid_student      CONSTANT PLS_INTEGER := -20101;
  c_err_student_not_active   CONSTANT PLS_INTEGER := -20102;
  c_err_course_full          CONSTANT PLS_INTEGER := -20103;
  c_err_invalid_score        CONSTANT PLS_INTEGER := -20104;
  c_err_grade_change         CONSTANT PLS_INTEGER := -20105;
  c_err_course_in_use        CONSTANT PLS_INTEGER := -20106;
  c_err_capacity_too_low     CONSTANT PLS_INTEGER := -20107;
  c_err_maintenance_mode     CONSTANT PLS_INTEGER := -20108;
  c_err_gpa_too_low          CONSTANT PLS_INTEGER := -20109;

  PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL);
  PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
  FUNCTION  is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS
  g_maintenance_mode BOOLEAN := FALSE;

  FUNCTION standard_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    CASE p_code
      WHEN c_err_invalid_student    THEN RETURN 'Invalid student data';
      WHEN c_err_student_not_active THEN RETURN 'Student is not active';
      WHEN c_err_course_full        THEN RETURN 'Course is full';
      WHEN c_err_invalid_score      THEN RETURN 'Invalid score';
      WHEN c_err_grade_change       THEN RETURN 'Grade cannot be changed directly';
      WHEN c_err_course_in_use      THEN RETURN 'Course still has enrollments';
      WHEN c_err_capacity_too_low   THEN RETURN 'Capacity too low for active enrollments';
      WHEN c_err_maintenance_mode   THEN RETURN 'Maintenance mode is on';
      WHEN c_err_gpa_too_low        THEN RETURN 'GPA too low for 500-level course';
      ELSE RETURN 'Unknown error';
    END CASE;
  END standard_text;

  PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL) IS
    v_msg VARCHAR2(4000);
  BEGIN
    v_msg := standard_text(p_code);
    IF p_detail IS NOT NULL THEN
      v_msg := v_msg || ': ' || p_detail;
    END IF;
    RAISE_APPLICATION_ERROR(p_code, v_msg);
  END raise_error;

  PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
  BEGIN
    g_maintenance_mode := p_on;
  END set_maintenance_mode;

  FUNCTION is_maintenance_mode RETURN BOOLEAN IS
  BEGIN
    RETURN g_maintenance_mode;
  END is_maintenance_mode;
END trg_support_pkg;
/

DECLARE
  v_code PLS_INTEGER;
BEGIN
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE=' || SQLCODE || ' SQLERRM=' || SQLERRM);
      IF SQLCODE = trg_support_pkg.c_err_course_full THEN
        DBMS_OUTPUT.PUT_LINE('PASS c_err_course_full');
      ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL c_err_course_full');
      END IF;
  END;
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'GPA 2.4');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE=' || SQLCODE || ' SQLERRM=' || SQLERRM);
      IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
        DBMS_OUTPUT.PUT_LINE('PASS c_err_gpa_too_low');
      ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL c_err_gpa_too_low');
      END IF;
  END;
  DBMS_OUTPUT.PUT_LINE('letter_grade(87.5)=' || reg_util_pkg.letter_grade(87.5));
  DBMS_OUTPUT.PUT_LINE('letter_grade(59)='   || reg_util_pkg.letter_grade(59));
  DBMS_OUTPUT.PUT_LINE('round_score(87.3)='   || reg_util_pkg.round_score(87.3));
  DBMS_OUTPUT.PUT_LINE('round_score(87.8)='   || reg_util_pkg.round_score(87.8));
END;
/