-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : every fixed value of the registrar module (R1-R10)
-- Public  : c_grade_a, c_grade_b, c_grade_c, c_grade_d,
--           c_pass_mark, c_score_min, c_score_max, c_score_step,
--           c_gpa_divisor, c_gpa_max, c_gpa_decimals,
--           c_min_gpa_500, c_level_500, c_tuition_per_credit,
--           c_student_active, c_enrollment_active,
--           c_action_enroll, c_action_enroll_rejected,
--           c_action_score, c_action_score_rejected,
--           c_action_gpa_update
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================
create or replace package reg_constants_pkg
is
    c_grade_a                constant number := 90;
    c_grade_b                constant number := 80;
    c_grade_c                constant number := 70;
    c_grade_d                constant number := 60;
    c_pass_mark              constant number := 60;

    c_score_min              constant number := 0;
    c_score_max              constant number := 100;
    c_score_step             constant number := 0.5;

    c_gpa_divisor            constant number := 25;
    c_gpa_max                constant number := 4;
    c_gpa_decimals           constant number := 2;

    c_min_gpa_500            constant number := 3.0;
    c_level_500              constant varchar2(1) := '5';

    c_tuition_per_credit     constant number := 150000;

    c_student_active         constant varchar2(20) := 'Active';
    c_enrollment_active      constant varchar2(20) := 'Active';

    c_action_enroll          constant varchar2(30) := 'ENROLL';
    c_action_enroll_rejected constant varchar2(30) := 'ENROLL_REJECTED';
    c_action_score           constant varchar2(30) := 'SCORE';
    c_action_score_rejected  constant varchar2(30) := 'SCORE_REJECTED';
    c_action_gpa_update      constant varchar2(30) := 'GPA_UPDATE';
end reg_constants_pkg;
/

set serveroutput on

begin
    dbms_output.put_line('grade bounds  : A ' || reg_constants_pkg.c_grade_a || ', B ' || reg_constants_pkg.c_grade_b || ', C ' || reg_constants_pkg.c_grade_c || ', D ' || reg_constants_pkg.c_grade_d);
    dbms_output.put_line('pass mark     : ' || reg_constants_pkg.c_pass_mark);
    dbms_output.put_line('score range   : ' || reg_constants_pkg.c_score_min || ' to ' || reg_constants_pkg.c_score_max || ', step ' || reg_constants_pkg.c_score_step);
    dbms_output.put_line('gpa           : divisor ' || reg_constants_pkg.c_gpa_divisor || ', max ' || reg_constants_pkg.c_gpa_max || ', decimals ' || reg_constants_pkg.c_gpa_decimals);
    dbms_output.put_line('500-level     : level ' || reg_constants_pkg.c_level_500 || ', min gpa ' || reg_constants_pkg.c_min_gpa_500);
    dbms_output.put_line('tuition       : ' || reg_constants_pkg.c_tuition_per_credit || ' per credit');
    dbms_output.put_line('status        : student ' || reg_constants_pkg.c_student_active || ', enrollment ' || reg_constants_pkg.c_enrollment_active);
    dbms_output.put_line('log actions   : ' || reg_constants_pkg.c_action_enroll || ', ' || reg_constants_pkg.c_action_enroll_rejected || ', ' || reg_constants_pkg.c_action_score || ', ' || reg_constants_pkg.c_action_score_rejected || ', ' || reg_constants_pkg.c_action_gpa_update);
end;
/

select object_name, object_type, status
from user_objects
where object_name = 'REG_CONSTANTS_PKG';
