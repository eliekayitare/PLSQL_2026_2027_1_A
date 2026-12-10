-- PACKAGE : reg_constants_pkg
-- Purpose : Single source of fixed Registrar Module business values (R1-R10).
-- Public  : Grade, score, GPA, capacity, tuition, status and log-action constants.

CREATE OR REPLACE PACKAGE reg_constants_pkg IS
    c_grade_a_min CONSTANT NUMBER := 90;
    c_grade_b_min CONSTANT NUMBER := 80;
    c_grade_c_min CONSTANT NUMBER := 70;
    c_grade_d_min CONSTANT NUMBER := 60;
    c_pass_mark CONSTANT NUMBER := 60;
    c_score_min CONSTANT NUMBER := 0;
    c_score_max CONSTANT NUMBER := 100;
    c_score_round_step CONSTANT NUMBER := 0.5;
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_gpa_max CONSTANT NUMBER := 4;
    c_gpa_500_min CONSTANT NUMBER := 3.0;
    c_500_level_min CONSTANT NUMBER := 500;
    c_600_level_exclusive CONSTANT NUMBER := 600;
    c_tuition_per_credit CONSTANT NUMBER := 150000;
    c_student_active CONSTANT VARCHAR2(20) := 'Active';
    c_student_inactive CONSTANT VARCHAR2(20) := 'Inactive';
    c_student_suspended CONSTANT VARCHAR2(20) := 'Suspended';
    c_student_graduated CONSTANT VARCHAR2(20) := 'Graduated';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_dropped CONSTANT VARCHAR2(20) := 'Dropped';
    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/

-- README Q1: A constants-only package needs no body because every public constant
-- is fully initialized in the specification. A tuition-rate change requires
-- recompiling the specification and dependent packages (and then validating them).
