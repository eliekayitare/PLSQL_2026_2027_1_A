-- ===========================================
-- package : reg_constants_pkg (specification only)
-- purpose : every fixed value of the registrar module (r1-r10)
-- public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_score_min, c_score_max, c_round_step,
--           c_gpa_divisor, c_gpa_max, c_min_gpa_500, c_tuition_per_credit,
--           c_student_active, c_enroll_active,
--           c_act_enroll, c_act_enroll_rejected, c_act_score,
--           c_act_score_rejected, c_act_gpa_update
-- author  : [alliance] | id: [28756]
-- ===========================================
create or replace package reg_constants_pkg as

  -- letter grade lower bounds (r6)
  c_grade_a_min          constant number := 90;
  c_grade_b_min          constant number := 80;
  c_grade_c_min          constant number := 70;
  c_grade_d_min          constant number := 60;
  c_pass_mark            constant number := 60;

  -- score range and rounding step (r5)
  c_score_min            constant number := 0;
  c_score_max            constant number := 100;
  c_round_step           constant number := 0.5;

  -- gpa (r7) and minimum gpa for 500-level courses (r4)
  c_gpa_divisor          constant number := 25;
  c_gpa_max              constant number := 4;
  c_min_gpa_500          constant number := 3.0;

  -- tuition per credit in rwf (r10)
  c_tuition_per_credit   constant number := 150000;

  -- status values (r1, r3, r10)
  c_student_active       constant varchar2(10) := 'Active';
  c_enroll_active        constant varchar2(10) := 'Active';

  -- log action names (r8)
  c_act_enroll           constant varchar2(30) := 'ENROLL';
  c_act_enroll_rejected  constant varchar2(30) := 'ENROLL_REJECTED';
  c_act_score            constant varchar2(30) := 'SCORE';
  c_act_score_rejected   constant varchar2(30) := 'SCORE_REJECTED';
  c_act_gpa_update       constant varchar2(30) := 'GPA_UPDATE';

end reg_constants_pkg;
/

show errors

-- check: the package compiled and is valid
select object_name, object_type, status
  from user_objects
 where object_name = 'REG_CONSTANTS_PKG';

-- check: constants can be read from plsql
set serveroutput on
begin
  dbms_output.put_line('tuition per credit : ' || reg_constants_pkg.c_tuition_per_credit);
  dbms_output.put_line('grade a lower bound: ' || reg_constants_pkg.c_grade_a_min);
  dbms_output.put_line('log action enroll  : ' || reg_constants_pkg.c_act_enroll);
end;
/