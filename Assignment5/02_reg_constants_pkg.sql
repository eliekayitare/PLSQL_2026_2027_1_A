-- =====================================================================
-- 02_reg_constants_pkg.sql  (Phase 1)
-- =====================================================================
set serveroutput on size unlimited

-- =====================================================================
-- PACKAGE : reg_constants_pkg
-- Purpose : one place for every fixed value the registrar module uses
--           (grade bounds, score range, GPA rules, tuition rate,
--           status values, log actions, rejection reasons, labels).
--           Specification only: constants need no body.
-- Public  : grade bounds  c_grade_a_min, c_grade_b_min, c_grade_c_min,
--                         c_grade_d_min, c_pass_mark
--           grade letters c_grade_a .. c_grade_f
--           scores        c_score_min, c_score_max, c_round_step
--           GPA           c_gpa_divisor, c_gpa_max, c_gpa_decimals,
--                         c_min_gpa_500, c_restricted_level
--           tuition       c_tuition_per_credit
--           statuses      c_student_active, c_enroll_active
--           log actions   c_log_enroll, c_log_enroll_rejected,
--                         c_log_score, c_log_score_rejected,
--                         c_log_gpa_update
--           can_enroll    c_ok, c_err_student_not_found,
--                         c_err_student_not_active,
--                         c_err_course_not_found, c_err_already_enrolled,
--                         c_err_course_full, c_err_gpa_too_low
--           labels        c_unknown_student, c_unknown_semester,
--                         c_not_graded, c_currency, c_money_format,
--                         c_money_nls, c_gpa_format, c_time_format
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- =====================================================================
create or replace package reg_constants_pkg is

  -- R6: lower bound of each letter grade, and the pass mark
  c_grade_a_min        constant number := 90;
  c_grade_b_min        constant number := 80;
  c_grade_c_min        constant number := 70;
  c_grade_d_min        constant number := 60;
  c_pass_mark          constant number := 60;

  -- R6: the letters themselves
  c_grade_a            constant varchar2(1) := 'A';
  c_grade_b            constant varchar2(1) := 'B';
  c_grade_c            constant varchar2(1) := 'C';
  c_grade_d            constant varchar2(1) := 'D';
  c_grade_f            constant varchar2(1) := 'F';

  -- R5: allowed score range and rounding step
  c_score_min          constant number := 0;
  c_score_max          constant number := 100;
  c_round_step         constant number := 0.5;

  -- R7: GPA = average score / 25, capped at 4, two decimals
  c_gpa_divisor        constant number := 25;
  c_gpa_max            constant number := 4;
  c_gpa_decimals       constant pls_integer := 2;

  -- R4: 500-level courses need a GPA of at least 3.0
  c_min_gpa_500        constant number := 3.0;
  c_restricted_level   constant pls_integer := 5;   -- first digit of the course number

  -- R10: tuition per credit, in RWF
  c_tuition_per_credit constant number := 150000;

  -- R1 / R3 / R10: status values
  c_student_active     constant varchar2(20) := 'Active';
  c_enroll_active      constant varchar2(20) := 'Active';

  -- R8: the five log actions (must match the check constraint)
  c_log_enroll          constant varchar2(30) := 'ENROLL';
  c_log_enroll_rejected constant varchar2(30) := 'ENROLL_REJECTED';
  c_log_score           constant varchar2(30) := 'SCORE';
  c_log_score_rejected  constant varchar2(30) := 'SCORE_REJECTED';
  c_log_gpa_update      constant varchar2(30) := 'GPA_UPDATE';

  -- R1 to R4: results of can_enroll, in the order they are checked
  c_ok                     constant varchar2(30) := 'OK';
  c_err_student_not_found  constant varchar2(30) := 'STUDENT NOT FOUND';
  c_err_student_not_active constant varchar2(30) := 'STUDENT NOT ACTIVE';
  c_err_course_not_found   constant varchar2(30) := 'COURSE NOT FOUND';
  c_err_already_enrolled   constant varchar2(30) := 'ALREADY ENROLLED';
  c_err_course_full        constant varchar2(30) := 'COURSE FULL';
  c_err_gpa_too_low        constant varchar2(30) := 'GPA TOO LOW';

  -- labels and formats used in messages and reports
  c_unknown_student    constant varchar2(30) := 'Unknown student';
  c_unknown_semester   constant varchar2(30) := 'unknown semester';
  c_not_graded         constant varchar2(30) := 'Not graded';
  c_currency           constant varchar2(10) := 'RWF';
  c_money_format       constant varchar2(30) := 'FM999G999G999G990';
  c_money_nls          constant varchar2(40) := 'NLS_NUMERIC_CHARACTERS=''.,''';
  c_gpa_format         constant varchar2(10) := 'fm0.00';
  c_time_format        constant varchar2(30) := 'YYYY-MM-DD HH24:MI:SS';

end reg_constants_pkg;
/

-- check: the package compiled, and there is no body
select object_name, object_type, status
  from user_objects
 where object_name = 'REG_CONSTANTS_PKG'
 order by object_type;

-- check: the constants can be read from PL/SQL
begin
  dbms_output.put_line('Tuition per credit : ' || reg_constants_pkg.c_tuition_per_credit);
  dbms_output.put_line('GPA divisor / max  : ' || reg_constants_pkg.c_gpa_divisor
                       || ' / ' || reg_constants_pkg.c_gpa_max);
  dbms_output.put_line('Min GPA for 500    : ' || to_char(reg_constants_pkg.c_min_gpa_500, 'fm0.0'));
  dbms_output.put_line('Active status      : ' || reg_constants_pkg.c_student_active);
end;
/
