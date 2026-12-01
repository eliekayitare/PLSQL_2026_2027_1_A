-- ===========================================
-- package : reg_constants_pkg
-- purpose : shared registrar constants for grades, scores, gpa, tuition and statuses
-- rules   : r4-r10
-- public  : constants
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

create or replace package reg_constants_pkg as
c_grade_a constant number := 90;
c_grade_b constant number := 80;
c_grade_c constant number := 70;
c_grade_d constant number := 60;
c_pass_mark constant number := 60;
c_score_min constant number := 0;
c_score_max constant number := 100;
c_rounding_step constant number := 0.5;
c_gpa_divisor constant number := 25;
c_gpa_max constant number := 4;
c_gpa_500_min constant number := 3.0;
c_tuition_per_credit constant number := 150000;
c_student_active constant varchar2(20) := 'Active';
c_enrollment_active constant varchar2(20) := 'Active';
c_log_enroll constant varchar2(30) := 'enroll';
c_log_enroll_rejected constant varchar2(30) := 'enroll_rejected';
c_log_score constant varchar2(30) := 'score';
c_log_score_rejected constant varchar2(30) := 'score_rejected';
c_log_gpa_update constant varchar2(30) := 'gpa_update';
end reg_constants_pkg;
/
