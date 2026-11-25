-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : every fixed value of the Registrar Module, defined once
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_score_min, c_score_max, c_score_step,
--           c_gpa_divisor, c_gpa_max, c_min_gpa_500_level, c_level_500_min,
--           c_tuition_per_credit, c_student_status_active,
--           c_enroll_status_active, c_act_enroll, c_act_enroll_rejected,
--           c_act_score, c_act_score_rejected, c_act_gpa_update
-- Author  : Kelly Tuyisenge | ID: 28417
-- ===========================================
create or replace package reg_constants_pkg
is
    -- letter grade lower bounds (R6)
    c_grade_a_min           constant number := 90;
    c_grade_b_min           constant number := 80;
    c_grade_c_min           constant number := 70;
    c_grade_d_min           constant number := 60;

    -- pass mark (same as the lowest passing grade, D)
    c_pass_mark             constant number := 60;

    -- score range and rounding step (R5)
    c_score_min             constant number := 0;
    c_score_max             constant number := 100;
    c_score_step            constant number := 0.5;

    -- gpa formula (R7)
    c_gpa_divisor           constant number := 25;
    c_gpa_max               constant number := 4;

    -- minimum gpa for 500-level courses (R4)
    c_min_gpa_500_level     constant number := 3.0;

    -- first course number counted as 500-level (R4)
    c_level_500_min         constant number := 500;

    -- tuition per credit in RWF (R10)
    c_tuition_per_credit    constant number := 150000;

    -- status values (R1, R3, R10)
    c_student_status_active constant varchar2(20) := 'Active';
    c_enroll_status_active  constant varchar2(20) := 'Active';

    -- log action names (R8)
    c_act_enroll            constant varchar2(30) := 'ENROLL';
    c_act_enroll_rejected   constant varchar2(30) := 'ENROLL_REJECTED';
    c_act_score             constant varchar2(30) := 'SCORE';
    c_act_score_rejected    constant varchar2(30) := 'SCORE_REJECTED';
    c_act_gpa_update        constant varchar2(30) := 'GPA_UPDATE';
end reg_constants_pkg;
/

show errors package reg_constants_pkg

select object_name, object_type, status
from user_objects
where object_name = 'REG_CONSTANTS_PKG';
