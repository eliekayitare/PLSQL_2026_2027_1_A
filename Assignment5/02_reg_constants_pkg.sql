 File: 02_reg_constants_pkg.sql
-- Phase1
Author:murisa francine
ID:20252SEN235
CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- Grade lower bounds and pass mark (R5, R6)
    c_grade_a_min      CONSTANT NUMBER       := 90;
    c_grade_b_min      CONSTANT NUMBER       := 80;
    c_grade_c_min      CONSTANT NUMBER       := 70;
    c_grade_d_min      CONSTANT NUMBER       := 60;
    c_pass_mark        CONSTANT NUMBER       := 60;

    -- Score bounds and rounding step (R5)
    c_score_min        CONSTANT NUMBER       := 0;
    c_score_max        CONSTANT NUMBER       := 100;
    c_round_step       CONSTANT NUMBER       := 0.5;

    -- GPA rules (R4, R7)
    c_gpa_divisor      CONSTANT NUMBER       := 25;
    c_gpa_max          CONSTANT NUMBER       := 4.00;
    c_min_gpa_500_lvl  CONSTANT NUMBER       := 3.00;
    c_course_500_min   CONSTANT NUMBER       := 500;

    -- Tuition rate (R10)
    c_tuition_per_cred CONSTANT NUMBER       := 150000;

    -- Status values (R1, R3, R10)
    c_status_active    CONSTANT VARCHAR2(20) := 'Active';

    -- Log action names (R8)
    c_act_enroll       CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rej   CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score        CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rej    CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_update   CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/
