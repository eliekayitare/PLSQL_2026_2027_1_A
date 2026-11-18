-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Storing constants
-- Public : all available valiables are public
-- Author : MUGISHA INTWALI Prince | ID: 20253sen036
-- ===========================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- 1. LETTER GRADE LOWER BOUNDS (RULE R6)
    c_grade_a_min CONSTANT NUMBER := 90;
    c_grade_b_min CONSTANT NUMBER := 80;
    c_grade_c_min CONSTANT NUMBER := 70;
    c_grade_d_min CONSTANT NUMBER := 60;
    c_grade_f_min CONSTANT NUMBER := 0;

    -- 2. PASS MARK
    c_pass_mark CONSTANT NUMBER := 60;

    -- 3. SCORE VALIDATION AND ROUNDING
    c_score_min CONSTANT NUMBER := 0;
    c_score_max CONSTANT NUMBER := 100;
    c_rounding_step CONSTANT NUMBER := 0.5;

    -- 4. GPA CONFIGURATION
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_gpa_max CONSTANT NUMBER := 4;
    c_min_gpa_500 CONSTANT NUMBER := 3.0;

    -- 5. TUITION CONFIGURATION
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- 6. STUDENT AND ENROLLMENT STATUS
    c_student_active CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';

    -- 7. REGISTRAR LOG ACTIONS
    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/