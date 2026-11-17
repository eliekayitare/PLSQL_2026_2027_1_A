
-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Stores fixed values used across
--           the Registrar Module.
-- Public : Grade boundaries, score rules,
--          GPA rules, tuition rate, statuses
--          and log action names.
-- Author : Mutangana Joseph | ID: 29061
-- ===========================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- Grade boundaries
    c_grade_a_min CONSTANT NUMBER := 90;
    c_grade_b_min CONSTANT NUMBER := 80;
    c_grade_c_min CONSTANT NUMBER := 70;
    c_grade_d_min CONSTANT NUMBER := 60;

    -- Score rules
    c_pass_mark CONSTANT NUMBER := 60;
    c_score_min CONSTANT NUMBER := 0;
    c_score_max CONSTANT NUMBER := 100;
    c_score_rounding_step CONSTANT NUMBER := 0.5;

    -- GPA rules
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_gpa_max CONSTANT NUMBER := 4.00;
    c_level_500_min_gpa CONSTANT NUMBER := 3.00;

    -- Tuition
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- Status values
    c_student_status_active CONSTANT VARCHAR2(30) := 'Active';
    c_enrollment_status_active CONSTANT VARCHAR2(30) := 'Active';

    -- Log action names
    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- Check compilation errors
SHOW ERRORS PACKAGE reg_constants_pkg;

-- Check package status
SELECT
    object_name,
    object_type,
    status
FROM USER_OBJECTS
WHERE object_name = 'REG_CONSTANTS_PKG'
ORDER BY object_type;
