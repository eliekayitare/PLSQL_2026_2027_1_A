-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0 - Packages
-- Phase 1: reg_constants_pkg (10 pts)
-- Script : 02_reg_constants_pkg.sql
-- Run as : HUSSINA (XEPDB1)
-- Author : Umutoni Hussina | ID: 28222
-- ============================================================

-- PACKAGE: reg_constants_pkg
-- Public: constants only; no package body is required.

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
-- Grade boundaries (R6)
    c_grade_a CONSTANT NUMBER := 90;
    c_grade_b CONSTANT NUMBER := 80;
    c_grade_c CONSTANT NUMBER := 70;
    c_grade_d CONSTANT NUMBER := 60;
    c_pass_mark CONSTANT NUMBER := 60;

-- Score validation and rounding (R5)
    c_score_min CONSTANT NUMBER := 0;
    c_score_max CONSTANT NUMBER := 100;
    c_rounding_step CONSTANT NUMBER := 0.5;

-- GPA calculation (R7)
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_gpa_max CONSTANT NUMBER := 4;
    c_min_gpa_500 CONSTANT NUMBER := 3.0;

-- Tuition (R10)
    c_tuition_per_credit CONSTANT NUMBER := 150000;

-- Status values
    c_active_status CONSTANT VARCHAR2(20) := 'Active';

-- Log action values (R8)
    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/

-- Check that the package specification compiled successfully.
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG'
ORDER BY object_type;

-- Display the declared constants from the package source.
SELECT line, text
FROM user_source
WHERE name = 'REG_CONSTANTS_PKG'
  AND type = 'PACKAGE'
ORDER BY line;
