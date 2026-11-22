
-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Centralized constants for Registrar Module 2.0
-- Public  : Grade boundaries, score limits, GPA rules,
--           tuition rate, statuses and log actions
-- Author  : justine umutoniwase | ID: 28782
-- ===========================================

create or replace package reg_constants_pkg as

    -- Grade boundaries (R6)
    c_grade_a_min constant number := 90;
    c_grade_b_min constant number := 80;
    c_grade_c_min constant number := 70;
    c_grade_d_min constant number := 60;
    c_pass_mark   constant number := 60;

    -- Score limits and rounding (R5)
    c_score_min     constant number := 0;
    c_score_max     constant number := 100;
    c_rounding_step constant number := 0.5;

    -- GPA rules (R7)
    c_gpa_divisor constant number := 25;
    c_gpa_max     constant number := 4;
    c_gpa_500_min constant number := 3.0;

    -- Tuition rate (R10)
    c_tuition_per_credit constant number := 150000;

    -- Student and enrollment statuses
    c_student_active    constant varchar2(30) := 'Active';
    c_enrollment_active constant varchar2(30) := 'Active';

    -- Logging actions (R8)
    c_log_enroll         constant varchar2(30) := 'ENROLL';
    c_log_enroll_rejected constant varchar2(30) := 'ENROLL_REJECTED';
    c_log_score          constant varchar2(30) := 'SCORE';
    c_log_score_rejected constant varchar2(30) := 'SCORE_REJECTED';
    c_log_gpa_update     constant varchar2(30) := 'GPA_UPDATE';

end reg_constants_pkg;
/

select object_name, object_type, status
from user_objects
where object_name = 'REG_CONSTANTS_PKG';