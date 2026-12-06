-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : single home for every business constant used by the
--           registrar module (grade thresholds, score limits, GPA
--           formula, tuition rate, status values, log action names)
-- Public  : c_grade_a_min .. c_grade_d_min, c_pass_mark,
--           c_score_min, c_score_max, c_round_step,
--           c_gpa_divisor, c_gpa_max,
--           c_restricted_level, c_min_gpa_restricted,
--           c_tuition_per_credit,
--           c_student_active, c_enrollment_active,
--           c_action_enroll, c_action_enroll_rejected,
--           c_action_score, c_action_score_rejected,
--           c_action_gpa_update,
--           tuition_per_credit (SQL-callable getter)
-- Rules   : R1, R4, R5, R6, R7, R8, R10
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
create or replace package reg_constants_pkg is

  -- R6: minimum score for each letter grade
  c_grade_a_min constant number := 90;
  c_grade_b_min constant number := 80;
  c_grade_c_min constant number := 70;
  c_grade_d_min constant number := 60;

  -- Pass mark - the lowest passing grade is a D
  c_pass_mark constant number := 60;

  -- R5: valid score range and the rounding step
  c_score_min  constant number := 0;
  c_score_max  constant number := 100;
  c_round_step constant number := 0.5;

  -- R7: GPA is the average score divided by this divisor, capped at the max
  c_gpa_divisor constant number := 25;
  c_gpa_max     constant number := 4;

  -- R4: courses at this level (first digit of the course number) require a minimum GPA
  c_restricted_level   constant varchar2(1) := '5';
  c_min_gpa_restricted constant number := 3.0;

  -- R10: tuition charged per credit, in RWF
  c_tuition_per_credit constant number := 150000;

  -- R1: status values used throughout the module
  c_student_active    constant varchar2(20) := 'Active';
  c_enrollment_active constant varchar2(20) := 'Active';

  -- R8: the five log action names
  c_action_enroll          constant varchar2(30) := 'ENROLL';
  c_action_enroll_rejected constant varchar2(30) := 'ENROLL_REJECTED';
  c_action_score           constant varchar2(30) := 'SCORE';
  c_action_score_rejected  constant varchar2(30) := 'SCORE_REJECTED';
  c_action_gpa_update      constant varchar2(30) := 'GPA_UPDATE';

  -- SQL-callable getter for the tuition rate. Oracle 21c does not allow
  -- direct package-constant references in plain SQL, so test queries
  -- call this function instead of hardcoding 150000.
  function tuition_per_credit return number;

end reg_constants_pkg;
/

-- The specification declares a function, so the package needs a body.
create or replace package body reg_constants_pkg is

  -- =============================================
  -- FUNCTION : tuition_per_credit
  -- Purpose  : returns the tuition rate per credit so plain SQL can use it.
  -- Params   : none
  -- Returns  : NUMBER - the value of c_tuition_per_credit (RWF)
  -- Rules    : R10
  -- =============================================
  function tuition_per_credit return number is
  begin
    return c_tuition_per_credit;
  end tuition_per_credit;

end reg_constants_pkg;
/
