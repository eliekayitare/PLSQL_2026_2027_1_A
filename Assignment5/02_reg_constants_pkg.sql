/* ============================================================================
   ASSIGNMENT 5 - REGISTRAR MODULE 2.0 (PACKAGES)
   Script  : 02_reg_constants_pkg.sql   (Phase 1 - constants package)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED

-- ===========================================
-- PACKAGE : reg_constants_pkg  (specification only - no body)
-- Purpose : every fixed value of the Registrar Module, defined once
-- Public  : grade bounds   c_grade_a_min, c_grade_b_min, c_grade_c_min,
--                          c_grade_d_min, c_pass_mark
--           letters        c_grade_a .. c_grade_f
--           scores         c_score_min, c_score_max, c_score_step
--           GPA            c_gpa_divisor, c_gpa_max, c_gpa_decimals,
--                          c_min_gpa_500, c_level_500_digit
--           tuition        c_tuition_per_credit, c_currency
--           statuses       c_student_active, c_enroll_active
--           log actions    c_act_enroll, c_act_enroll_rejected,
--                          c_act_score, c_act_score_rejected,
--                          c_act_gpa_update
-- Rules   : R4, R5, R6, R7, R8, R10 (values only)
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg
IS
  -- R6: lower bound of each letter grade, and the pass mark
  c_grade_a_min         CONSTANT NUMBER := 90;
  c_grade_b_min         CONSTANT NUMBER := 80;
  c_grade_c_min         CONSTANT NUMBER := 70;
  c_grade_d_min         CONSTANT NUMBER := 60;
  c_pass_mark           CONSTANT NUMBER := 60;

  c_grade_a             CONSTANT VARCHAR2(1) := 'A';
  c_grade_b             CONSTANT VARCHAR2(1) := 'B';
  c_grade_c             CONSTANT VARCHAR2(1) := 'C';
  c_grade_d             CONSTANT VARCHAR2(1) := 'D';
  c_grade_f             CONSTANT VARCHAR2(1) := 'F';

  -- R5: score range and rounding step
  c_score_min           CONSTANT NUMBER := 0;
  c_score_max           CONSTANT NUMBER := 100;
  c_score_step          CONSTANT NUMBER := 0.5;

  -- R7: GPA formula
  c_gpa_divisor         CONSTANT NUMBER := 25;
  c_gpa_max             CONSTANT NUMBER := 4;
  c_gpa_decimals        CONSTANT PLS_INTEGER := 2;

  -- R4: 500-level courses (first digit of the course number) need GPA >= 3.0
  c_min_gpa_500         CONSTANT NUMBER := 3.0;
  c_level_500_digit     CONSTANT VARCHAR2(1) := '5';

  -- R10: tuition
  c_tuition_per_credit  CONSTANT NUMBER := 150000;
  c_currency            CONSTANT VARCHAR2(3) := 'RWF';

  -- Status values used by the module (R1, R3)
  c_student_active      CONSTANT VARCHAR2(20) := 'Active';
  c_enroll_active       CONSTANT VARCHAR2(20) := 'Active';

  -- R8: the five REGISTRAR_LOG action names
  c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/

SHOW ERRORS

-- Quick check: constants can be read from PL/SQL
BEGIN
  DBMS_OUTPUT.PUT_LINE('Tuition per credit : ' || reg_constants_pkg.c_tuition_per_credit);
  DBMS_OUTPUT.PUT_LINE('GPA divisor / max  : ' || reg_constants_pkg.c_gpa_divisor
                       || ' / ' || reg_constants_pkg.c_gpa_max);
  DBMS_OUTPUT.PUT_LINE('A starts at        : ' || reg_constants_pkg.c_grade_a_min);
END;
/
