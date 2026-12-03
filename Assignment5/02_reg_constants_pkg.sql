-- =============================================
-- PACKAGE : reg_constants_pkg (specification only, no body)
-- Purpose : every fixed value of the Registrar Module, defined once
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_score_min, c_score_max, c_round_step,
--           c_gpa_divisor, c_gpa_max, c_restricted_level, c_min_gpa_restricted,
--           c_tuition_per_credit, c_student_active, c_enrollment_active,
--           c_action_enroll, c_action_enroll_rejected, c_action_score,
--           c_action_score_rejected, c_action_gpa_update
-- Author  : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace package reg_constants_pkg is

  -- R6: lower bound of each letter grade
  c_grade_a_min constant number := 90;
  c_grade_b_min constant number := 80;
  c_grade_c_min constant number := 70;
  c_grade_d_min constant number := 60;

  -- pass mark = lowest passing grade (D)
  c_pass_mark constant number := 60;

  -- R5: allowed score range and rounding step
  c_score_min constant number := 0;
  c_score_max constant number := 100;
  c_round_step constant number := 0.5;

  -- R7: GPA = average score / divisor, never above the maximum
  c_gpa_divisor constant number := 25;
  c_gpa_max constant number := 4;

  -- R4: level (first digit of the course code number) that needs a minimum GPA
  c_restricted_level constant varchar2(1) := '5';
  c_min_gpa_restricted constant number := 3.0;

  -- R10: tuition per credit in RWF
  c_tuition_per_credit constant number := 150000;

  -- R1: status values used by the module
  c_student_active constant varchar2(20) := 'Active';
  c_enrollment_active constant varchar2(20) := 'Active';

  -- R8: the five log action names
  c_action_enroll constant varchar2(30) := 'ENROLL';
  c_action_enroll_rejected constant varchar2(30) := 'ENROLL_REJECTED';
  c_action_score constant varchar2(30) := 'SCORE';
  c_action_score_rejected constant varchar2(30) := 'SCORE_REJECTED';
  c_action_gpa_update constant varchar2(30) := 'GPA_UPDATE';

end reg_constants_pkg;
/
