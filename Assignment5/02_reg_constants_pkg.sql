-- =====================================================================
-- PACKAGE: reg_constants_pkg
-- Purpose: single place for every fixed value of the Registrar Module
--          (grade boundaries, score range, GPA formula, tuition rate,
--          status values, log action names). Specification only.
-- Public : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--          c_pass_mark, c_score_min, c_score_max, c_score_step,
--          c_gpa_divisor, c_gpa_max, c_gpa_decimals,
--          c_min_gpa_advanced, c_advanced_level,
--          c_tuition_per_credit,
--          c_student_active, c_enrollment_active,
--          c_act_enroll, c_act_enroll_rejected, c_act_score,
--          c_act_score_rejected, c_act_gpa_update
-- Author : SHEMA Remy  ID: 29059
-- =====================================================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS

  -- Letter grade lower bounds (R6); anything below c_grade_d_min is F
  c_grade_a_min        CONSTANT NUMBER := 90;
  c_grade_b_min        CONSTANT NUMBER := 80;
  c_grade_c_min        CONSTANT NUMBER := 70;
  c_grade_d_min        CONSTANT NUMBER := 60;

  -- Pass mark: lowest passing score (a D)
  c_pass_mark          CONSTANT NUMBER := 60;

  -- Score range and rounding step (R5)
  c_score_min          CONSTANT NUMBER := 0;
  c_score_max          CONSTANT NUMBER := 100;
  c_score_step         CONSTANT NUMBER := 0.5;

  -- GPA formula (R7): average score / divisor, rounded, capped at max
  c_gpa_divisor        CONSTANT NUMBER := 25;
  c_gpa_max            CONSTANT NUMBER := 4;
  c_gpa_decimals       CONSTANT PLS_INTEGER := 2;

  -- 500-level (advanced) courses need a minimum GPA (R4)
  c_min_gpa_advanced   CONSTANT NUMBER := 3.0;
  c_advanced_level     CONSTANT NUMBER := 500;

  -- Tuition (R10), in RWF per credit
  c_tuition_per_credit CONSTANT NUMBER := 150000;

  -- Status values used by the module (R1, R3, R10)
  c_student_active     CONSTANT VARCHAR2(20) := 'Active';
  c_enrollment_active  CONSTANT VARCHAR2(20) := 'Active';

  -- Log action names (R8), must match the CHECK constraint on REGISTRAR_LOG
  c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS PACKAGE reg_constants_pkg


-- Verification 1: the package exists, has a specification and NO body
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG';

-- Verification 2: the constants can be read from PL/SQL
SET SERVEROUTPUT ON
BEGIN
  DBMS_OUTPUT.PUT_LINE('Grade A from      : ' || reg_constants_pkg.c_grade_a_min);
  DBMS_OUTPUT.PUT_LINE('Score range       : ' || reg_constants_pkg.c_score_min
                       || ' - ' || reg_constants_pkg.c_score_max);
  DBMS_OUTPUT.PUT_LINE('Rounding step     : ' || reg_constants_pkg.c_score_step);
  DBMS_OUTPUT.PUT_LINE('GPA divisor / max : ' || reg_constants_pkg.c_gpa_divisor
                       || ' / ' || reg_constants_pkg.c_gpa_max);
  DBMS_OUTPUT.PUT_LINE('Tuition per credit: ' || reg_constants_pkg.c_tuition_per_credit);
  DBMS_OUTPUT.PUT_LINE('Active status     : ' || reg_constants_pkg.c_student_active);
  DBMS_OUTPUT.PUT_LINE('Log action        : ' || reg_constants_pkg.c_act_enroll_rejected);
END;
/