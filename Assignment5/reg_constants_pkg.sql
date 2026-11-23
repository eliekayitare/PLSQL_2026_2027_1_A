
/*
Uwingeli Romeo
ID: 28418
Assignment 5 - Phase 1
Constants Package
*/

create or replace package reg_constants_pkg as

    -- grade boundaries
    c_min_grade_a constant number := 90;
    c_min_grade_b constant number := 80;
    c_min_grade_c constant number := 70;
    c_min_grade_d constant number := 60;

    c_pass_mark constant number := 60;

    -- score rules
    c_min_score constant number := 0;
    c_max_score constant number := 100;
    c_score_step constant number := 0.5;

    -- GPA rules
    c_gpa_divisor constant number := 25;
    c_max_gpa constant number := 4.00;
    c_min_gpa_500 constant number := 3.00;

    -- tuition
    c_tuition_per_credit constant number := 150000;

    -- student status
    c_status_active constant varchar2(20) := 'Active';

    -- registrar log actions
    c_action_enroll constant varchar2(30) := 'ENROLL';
    c_action_enroll_rejected constant varchar2(30) := 'ENROLL_REJECTED';
    c_action_score constant varchar2(30) := 'SCORE';
    c_action_score_rejected constant varchar2(30) := 'SCORE_REJECTED';
    c_action_gpa_update constant varchar2(30) := 'GPA_UPDATE';

end reg_constants_pkg;
/
