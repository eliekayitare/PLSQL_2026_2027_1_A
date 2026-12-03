-- =====================================================================
-- INSY 8311 - Assignment 5 : Registrar Module 2.0 (Packages)
-- Script  : 02_reg_constants_pkg.sql   (Phase 1)
-- Author  : Umubyeyi Alida | ID: 26459
-- =====================================================================
SET SERVEROUTPUT ON

-- ===========================================
-- PACKAGE : reg_constants_pkg   (specification only - no body)
-- Purpose : every fixed value of the Registrar Module, defined once
-- Public  : grade boundaries   c_grade_a_min, c_grade_b_min,
--                              c_grade_c_min, c_grade_d_min, c_pass_mark
--           scores             c_score_min, c_score_max, c_round_step
--           GPA                c_gpa_divisor, c_gpa_max, c_gpa_decimals,
--                              c_avg_decimals
--           500-level rule     c_advanced_level_digit, c_min_gpa_advanced
--           tuition            c_tuition_per_credit, c_currency
--           status values      c_status_active, c_enrollment_active
--           log actions        c_log_enroll, c_log_enroll_rejected,
--                              c_log_score, c_log_score_rejected,
--                              c_log_gpa_update
-- Rules   : values for R1, R3-R8, R10
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg
IS
   -- R6: lower bound of each letter grade (below c_grade_d_min = F)
   c_grade_a_min          CONSTANT NUMBER := 90;
   c_grade_b_min          CONSTANT NUMBER := 80;
   c_grade_c_min          CONSTANT NUMBER := 70;
   c_grade_d_min          CONSTANT NUMBER := 60;
   c_pass_mark            CONSTANT NUMBER := 60;

   -- R5: score range and rounding step
   c_score_min            CONSTANT NUMBER := 0;
   c_score_max            CONSTANT NUMBER := 100;
   c_round_step           CONSTANT NUMBER := 0.5;

   -- R7: GPA formula
   c_gpa_divisor          CONSTANT NUMBER      := 25;
   c_gpa_max              CONSTANT NUMBER      := 4;
   c_gpa_decimals         CONSTANT PLS_INTEGER := 2;   -- GPA rounded to 2 dp
   c_avg_decimals         CONSTANT PLS_INTEGER := 2;   -- average rounded to 2 dp

   -- R4: 500-level courses (first digit of the code number) need GPA >= 3.0
   c_advanced_level_digit CONSTANT VARCHAR2(1) := '5';
   c_min_gpa_advanced     CONSTANT NUMBER      := 3.0;

   -- R10: tuition
   c_tuition_per_credit   CONSTANT NUMBER       := 150000;
   c_currency             CONSTANT VARCHAR2(3)  := 'RWF';

   -- R1 / R3: status values used by the module
   c_status_active        CONSTANT VARCHAR2(20) := 'Active';   -- STUDENTS.status
   c_enrollment_active    CONSTANT VARCHAR2(20) := 'Active';   -- ENROLLMENTS.status

   -- R8: the five REGISTRAR_LOG action names
   c_log_enroll           CONSTANT VARCHAR2(30) := 'ENROLL';
   c_log_enroll_rejected  CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
   c_log_score            CONSTANT VARCHAR2(30) := 'SCORE';
   c_log_score_rejected   CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
   c_log_gpa_update       CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/

-- Compilation check
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG';

-- Quick look at a few values
BEGIN
   DBMS_OUTPUT.PUT_LINE('A from '         || reg_constants_pkg.c_grade_a_min
      || ', GPA divisor '                 || reg_constants_pkg.c_gpa_divisor
      || ', tuition per credit '          || reg_constants_pkg.c_tuition_per_credit
      || ', active status '               || reg_constants_pkg.c_status_active);
END;
/
