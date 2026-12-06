set serveroutput on size unlimited

-- PACKAGE : reg_constants_pkg
-- Purpose : keeps every fixed value of the module in one place (no body needed)
-- Public  : all the c_ constants below
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
create or replace package reg_constants_pkg is

  c_grade_a_min        constant number := 90;
  c_grade_b_min        constant number := 80;
  c_grade_c_min        constant number := 70;
  c_grade_d_min        constant number := 60;
  c_pass_mark          constant number := 60;

  c_grade_a            constant varchar2(1) := 'A';
  c_grade_b            constant varchar2(1) := 'B';
  c_grade_c            constant varchar2(1) := 'C';
  c_grade_d            constant varchar2(1) := 'D';
  c_grade_f            constant varchar2(1) := 'F';

  c_score_min          constant number := 0;
  c_score_max          constant number := 100;
  c_round_step         constant number := 0.5;

  c_gpa_divisor        constant number := 25;
  c_gpa_max            constant number := 4;
  c_gpa_decimals       constant pls_integer := 2;

  c_min_gpa_500        constant number := 3.0;
  c_restricted_level   constant pls_integer := 5;

  c_tuition_per_credit constant number := 150000;

  c_student_active     constant varchar2(20) := 'Active';
  c_enroll_active      constant varchar2(20) := 'Active';

  c_log_enroll          constant varchar2(30) := 'ENROLL';
  c_log_enroll_rejected constant varchar2(30) := 'ENROLL_REJECTED';
  c_log_score           constant varchar2(30) := 'SCORE';
  c_log_score_rejected  constant varchar2(30) := 'SCORE_REJECTED';
  c_log_gpa_update      constant varchar2(30) := 'GPA_UPDATE';

  c_ok                     constant varchar2(30) := 'OK';
  c_err_student_not_found  constant varchar2(30) := 'STUDENT NOT FOUND';
  c_err_student_not_active constant varchar2(30) := 'STUDENT NOT ACTIVE';
  c_err_course_not_found   constant varchar2(30) := 'COURSE NOT FOUND';
  c_err_already_enrolled   constant varchar2(30) := 'ALREADY ENROLLED';
  c_err_course_full        constant varchar2(30) := 'COURSE FULL';
  c_err_gpa_too_low        constant varchar2(30) := 'GPA TOO LOW';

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

select object_name, object_type, status
  from user_objects
 where object_name = 'REG_CONSTANTS_PKG'
 order by object_type;

begin
  dbms_output.put_line('Tuition per credit : ' || reg_constants_pkg.c_tuition_per_credit);
  dbms_output.put_line('GPA divisor / max  : ' || reg_constants_pkg.c_gpa_divisor
                       || ' / ' || reg_constants_pkg.c_gpa_max);
  dbms_output.put_line('Min GPA for 500    : ' || to_char(reg_constants_pkg.c_min_gpa_500, 'fm0.0'));
  dbms_output.put_line('Active status      : ' || reg_constants_pkg.c_student_active);
end;
/
