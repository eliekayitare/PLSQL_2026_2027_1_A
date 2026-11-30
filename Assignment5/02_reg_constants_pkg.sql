
-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
-- Phase 1: Constants Package
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- =========================================================

-- PACKAGE : reg_constants_pkg
-- Purpose : Central location for all fixed Registrar values.
-- Public  : Grade thresholds, score limits, GPA rules,
--           tuition rate, statuses and log action names.
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- =========================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- Grade thresholds (R6)
    c_grade_a CONSTANT NUMBER := 90;
    c_grade_b CONSTANT NUMBER := 80;
    c_grade_c CONSTANT NUMBER := 70;
    c_grade_d CONSTANT NUMBER := 60;
    c_pass_mark CONSTANT NUMBER := 60;

    -- Score limits and rounding (R5)
    c_min_score CONSTANT NUMBER := 0;
    c_max_score CONSTANT NUMBER := 100;
    c_round_step CONSTANT NUMBER := 0.5;

    -- GPA rules (R4 and R7)
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_max_gpa CONSTANT NUMBER := 4;
    c_500_level_min_gpa CONSTANT NUMBER := 3.0;

    -- Tuition rule (R10)
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- Student and enrollment statuses
    c_student_active_status CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active_status CONSTANT VARCHAR2(20) := 'Active';

    -- Registrar log actions (R8)
    c_action_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_action_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_action_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_action_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_action_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS PACKAGE reg_constants_pkg;

-- Verify package compilation
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REG_CONSTANTS_PKG'
ORDER BY OBJECT_TYPE;
