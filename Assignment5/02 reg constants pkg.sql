-- ============================================================
-- Phase 1 : reg_constants_pkg (specification only, no body)
-- ============================================================
-- ============================================
-- PACKAGE : reg_constants_pkg
-- Purpose : every fixed value of the Registrar Module in one place
-- Public  : c_* constants (grades, score range, GPA, tuition, statuses, log actions)
-- Author  : MUGISHA DAVID ID: 28351
-- ============================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS
  -- R6: lower bound of each letter grade
  c_grade_a_min          CONSTANT NUMBER := 90;
  c_grade_b_min          CONSTANT NUMBER := 80;
  c_grade_c_min          CONSTANT NUMBER := 70;
  c_grade_d_min          CONSTANT NUMBER := 60;
  c_pass_mark            CONSTANT NUMBER := 60;

  -- R5: score range and rounding step
  c_score_min            CONSTANT NUMBER := 0;
  c_score_max            CONSTANT NUMBER := 100;
  c_score_step           CONSTANT NUMBER := 0.5;

  -- R7: GPA
  c_gpa_divisor          CONSTANT NUMBER := 25;
  c_gpa_max              CONSTANT NUMBER := 4;

  -- R4: 500-level courses
  c_advanced_course_level CONSTANT PLS_INTEGER := 500;
  c_min_gpa_advanced     CONSTANT NUMBER := 3.0;

  -- R10: tuition
  c_tuition_per_credit   CONSTANT NUMBER := 150000;

  -- statuses
  c_student_active       CONSTANT VARCHAR2(10) := 'Active';
  c_enrollment_active    CONSTANT VARCHAR2(10) := 'Active';

  -- R8: log action names
  c_act_enroll           CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected  CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score            CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected   CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update       CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/