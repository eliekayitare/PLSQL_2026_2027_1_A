-- ===========================================
-- Package : reg_constants_pkg
-- Purpose : The centralized constants for AUCA Registrar module 2.0 (R1-R10)
-- Public  : c_grade_a, c_grade_b, c_grade_c, c_grade_d, c_pass_mark,
--           c_min_score, c_max_score, c_round_step, c_gpa_divisor,
--           c_max_gpa, c_min_500_gpa, c_tuition_per_credit,
--           c_status_active, c_action_enroll, c_action_enroll_rejected,
--           c_action_score, c_action_score_rejected, c_action_gpa_update
-- Author  : Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
create or replace package reg_constants_pkg is
    c_grade_a                constant number := 90;
    c_grade_b                constant number := 80;
    c_grade_c                constant number := 70;
    c_grade_d                constant number := 60;
    c_pass_mark              constant number := 60;
    c_min_score              constant number := 0;
    c_max_score              constant number := 100;
    c_round_step             constant number := 0.5;
    c_gpa_divisor            constant number := 25;
    c_max_gpa                constant number := 4;
    c_min_500_gpa            constant number := 3.0;
    c_tuition_per_credit     constant number := 150000;
    c_status_active          constant varchar2(20) := 'Active';
    c_action_enroll          constant varchar2(30) := 'ENROLL';
    c_action_enroll_rejected constant varchar2(30) := 'ENROLL_REJECTED';
    c_action_score           constant varchar2(30) := 'SCORE';
    c_action_score_rejected  constant varchar2(30) := 'SCORE_REJECTED';
    c_action_gpa_update      constant varchar2(30) := 'GPA_UPDATE';
end reg_constants_pkg;
/