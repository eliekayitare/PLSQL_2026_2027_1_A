-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : every fixed value of the Registrar Module, defined once.
--           Specification only: constants need no body.
-- Public  : c_grade_a_min .. c_grade_d_min, c_pass_mark,
--           c_score_min, c_score_max, c_score_step,
--           c_gpa_divisor, c_gpa_max, c_gpa_decimals,
--           c_min_gpa_500, c_restricted_level,
--           c_tuition_per_credit,
--           c_student_active, c_enrollment_active,
--           c_act_enroll, c_act_enroll_rejected, c_act_score,
--           c_act_score_rejected, c_act_gpa_update
-- Rules   : R4, R5, R6, R7, R10
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE reg_constants_pkg IS

  -- R6: lower bound of each letter grade
  c_grade_a_min        CONSTANT NUMBER := 90;
  c_grade_b_min        CONSTANT NUMBER := 80;
  c_grade_c_min        CONSTANT NUMBER := 70;
  c_grade_d_min        CONSTANT NUMBER := 60;
  c_pass_mark          CONSTANT NUMBER := 60;

  -- R5: allowed score range and rounding step
  c_score_min          CONSTANT NUMBER := 0;
  c_score_max          CONSTANT NUMBER := 100;
  c_score_step         CONSTANT NUMBER := 0.5;

  -- R7: GPA formula
  c_gpa_divisor        CONSTANT NUMBER := 25;
  c_gpa_max            CONSTANT NUMBER := 4;
  c_gpa_decimals       CONSTANT NUMBER := 2;

  -- R4: 500-level courses need a minimum GPA
  c_min_gpa_500        CONSTANT NUMBER := 3.0;
  c_restricted_level   CONSTANT NUMBER := 5;

  -- R10: tuition
  c_tuition_per_credit CONSTANT NUMBER := 150000;

  -- status values
  c_student_active     CONSTANT VARCHAR2(10) := 'Active';
  c_enrollment_active  CONSTANT VARCHAR2(10) := 'Active';

  -- R8: the five log action names
  c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS

-- Quick check that the constants can be read
BEGIN
  DBMS_OUTPUT.PUT_LINE('Tuition per credit : ' || reg_constants_pkg.c_tuition_per_credit);
  DBMS_OUTPUT.PUT_LINE('Grade A starts at  : ' || reg_constants_pkg.c_grade_a_min);
  DBMS_OUTPUT.PUT_LINE('Score step         : ' || reg_constants_pkg.c_score_step);
END;
/
