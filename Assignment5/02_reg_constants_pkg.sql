-- ============================================================
-- 02_reg_constants_pkg.sql (Phase 1: Constants Package)
-- AUCA Course: INSY 8311

-- ============================================================

SET SERVEROUTPUT ON;

-- PACKAGE: reg_constants_pkg
-- Purpose: Fixed business-rule constants (R1-R10) and log actions
-- Public: Grade bounds, pass mark, score range, GPA,
--         500-level GPA, tuition rate, status and actions

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

  -- Grade bounds (Rule R6)
  c_grade_a_min        CONSTANT NUMBER := 90;
  c_grade_b_min        CONSTANT NUMBER := 80;
  c_grade_c_min        CONSTANT NUMBER := 70;
  c_grade_d_min        CONSTANT NUMBER := 60;
  c_pass_mark          CONSTANT NUMBER := 60;

  -- Letter grades (Rule R6)
  c_grade_a            CONSTANT VARCHAR2(1) := 'A';
  c_grade_b            CONSTANT VARCHAR2(1) := 'B';
  c_grade_c            CONSTANT VARCHAR2(1) := 'C';
  c_grade_d            CONSTANT VARCHAR2(1) := 'D';
  c_grade_f            CONSTANT VARCHAR2(1) := 'F';

  -- Score range and rounding (Rule R5)
  c_score_min          CONSTANT NUMBER := 0;
  c_score_max          CONSTANT NUMBER := 100;
  c_score_round_step   CONSTANT NUMBER := 0.5;

  -- GPA parameters (Rule R7)
  c_gpa_divisor        CONSTANT NUMBER := 25;
  c_gpa_max            CONSTANT NUMBER := 4.00;
  c_gpa_decimals       CONSTANT NUMBER := 2;

  -- 500-level eligibility (Rule R4)
  c_level_500_min      CONSTANT NUMBER := 500;
  c_level_500_min_gpa  CONSTANT NUMBER := 3.00;

  -- Tuition rate per credit (Rule R10)
  c_tuition_per_credit CONSTANT NUMBER := 150000;

  -- Status values (Rules R1, R3, R10)
  c_status_active      CONSTANT VARCHAR2(20) := 'Active';

  -- Log action names (Rule R8)
  c_act_enroll         CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rej     CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score          CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rej      CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update     CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- Verify package specification
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG';


