
-- =====================================================
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0 - PACKAGES
-- PHASE 1: REGISTRAR CONSTANTS PACKAGE
-- Student: MUTWARE Shammah
-- Student ID: 20253SEN015
-- File: 02_reg_constants_pkg.sql
-- =====================================================

-- =====================================================
-- PACKAGE SPECIFICATION: REG_CONSTANTS_PKG
-- Stores shared business rules and constant values
-- =====================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- Grade boundaries
    c_grade_a_min CONSTANT NUMBER := 90;
    c_grade_b_min CONSTANT NUMBER := 80;
    c_grade_c_min CONSTANT NUMBER := 70;
    c_grade_d_min CONSTANT NUMBER := 60;
    c_grade_f_min CONSTANT NUMBER := 0;

    -- Pass mark
    c_pass_mark CONSTANT NUMBER := 60;

    -- Score limits
    c_min_score CONSTANT NUMBER := 0;
    c_max_score CONSTANT NUMBER := 100;

    -- Score rounding
    c_rounding_step CONSTANT NUMBER := 0.5;

    -- GPA rules
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_max_gpa CONSTANT NUMBER := 4;
    c_min_gpa_500_level CONSTANT NUMBER := 3.0;

    -- Tuition
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- Active statuses
    c_student_active CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';

    -- Registrar log action names
    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- =====================================================
-- END OF PHASE 1
-- =====================================================
