-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : single source of every fixed value (R1-R10)
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min,
--           c_grade_d_min, c_pass_mark,
--           c_score_min, c_score_max, c_score_step,
--           c_gpa_divisor, c_gpa_max, c_gpa_500_min,
--           c_tuition_per_credit, c_status_active,
--           c_log_enroll, c_log_enroll_rejected, c_log_score,
--           c_log_score_rejected, c_log_gpa_update
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg IS
  c_grade_a_min CONSTANT NUMBER := 90;
  c_grade_b_min CONSTANT NUMBER := 80;
  c_grade_c_min CONSTANT NUMBER := 70;
  c_grade_d_min CONSTANT NUMBER := 60;
  c_pass_mark    CONSTANT NUMBER := 60;

  c_score_min  CONSTANT NUMBER := 0;
  c_score_max  CONSTANT NUMBER := 100;
  c_score_step CONSTANT NUMBER := 0.5;

  c_gpa_divisor CONSTANT NUMBER := 25;
  c_gpa_max     CONSTANT NUMBER := 4;
  c_gpa_500_min CONSTANT NUMBER := 3.0;

  c_tuition_per_credit CONSTANT NUMBER := 150000;

  c_status_active CONSTANT VARCHAR2(20) := 'Active';

  c_log_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_log_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_log_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_log_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/