-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5 (Project): Registrar Module 2.0 - Packages
-- Phase 1 : reg_constants_pkg (10 pts)
-- Script  : 02_reg_constants_pkg.sql
-- Run as  : lecturer (XEPDB1), after 01_setup_and_baseline.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200

-- ===========================================
-- PACKAGE : reg_constants_pkg   (specification only, no body)
-- Purpose : holds every fixed value of the Registrar Module in
--           ONE place, so that a value is never typed twice.
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min,
--           c_grade_d_min, c_pass_mark            (R6)
--           c_min_score, c_max_score, c_round_step (R5)
--           c_gpa_divisor, c_gpa_max               (R7)
--           c_min_gpa_500, c_advanced_level_digit  (R4)
--           c_tuition_per_credit                   (R10)
--           c_student_active, c_enrollment_active  (R1, R3)
--           c_act_enroll, c_act_enroll_rejected, c_act_score,
--           c_act_score_rejected, c_act_gpa_update (R8)
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg IS

    -- R6: lower bound of each letter grade
    c_grade_a_min  CONSTANT NUMBER := 90;   -- 90 and above  = A
    c_grade_b_min  CONSTANT NUMBER := 80;   -- 80 to below 90 = B
    c_grade_c_min  CONSTANT NUMBER := 70;   -- 70 to below 80 = C
    c_grade_d_min  CONSTANT NUMBER := 60;   -- 60 to below 70 = D, below 60 = F
    c_pass_mark    CONSTANT NUMBER := 60;   -- lowest passing score

    -- R5: allowed score range and rounding step
    c_min_score    CONSTANT NUMBER := 0;
    c_max_score    CONSTANT NUMBER := 100;
    c_round_step   CONSTANT NUMBER := 0.5;

    -- R7: GPA = average score / c_gpa_divisor, never above c_gpa_max
    c_gpa_divisor  CONSTANT NUMBER := 25;
    c_gpa_max      CONSTANT NUMBER := 4;

    -- R4: 500-level courses need this GPA (the level is the first
    --     digit found in the course code: CS501 -> '5')
    c_min_gpa_500          CONSTANT NUMBER      := 3.0;
    c_advanced_level_digit CONSTANT VARCHAR2(1) := '5';

    -- R10: tuition in RWF per credit
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- R1 and R3: status values used by the module
    c_student_active    CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';

    -- R8: the five action names of REGISTRAR_LOG
    c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- ============================================================
-- Proof: read the constants from outside the package
-- (constants of a package can be used in PL/SQL, but not directly
--  in a plain SELECT, so they are printed from a PL/SQL block)
-- ============================================================
BEGIN
    DBMS_OUTPUT.PUT_LINE('Grade limits A/B/C/D : ' || reg_constants_pkg.c_grade_a_min || ' / '
                         || reg_constants_pkg.c_grade_b_min || ' / '
                         || reg_constants_pkg.c_grade_c_min || ' / '
                         || reg_constants_pkg.c_grade_d_min);
    DBMS_OUTPUT.PUT_LINE('Pass mark            : ' || reg_constants_pkg.c_pass_mark);
    DBMS_OUTPUT.PUT_LINE('Score range / step   : ' || reg_constants_pkg.c_min_score || ' to '
                         || reg_constants_pkg.c_max_score || ' step '
                         || TO_CHAR(reg_constants_pkg.c_round_step, 'FM0.0',
                                    'NLS_NUMERIC_CHARACTERS=''.,'''));
    DBMS_OUTPUT.PUT_LINE('GPA divisor / maximum: ' || reg_constants_pkg.c_gpa_divisor || ' / '
                         || reg_constants_pkg.c_gpa_max);
    DBMS_OUTPUT.PUT_LINE('Minimum GPA 500-level: ' || TO_CHAR(reg_constants_pkg.c_min_gpa_500, 'FM0.0',
                                    'NLS_NUMERIC_CHARACTERS=''.,'''));
    DBMS_OUTPUT.PUT_LINE('Tuition per credit   : ' || reg_constants_pkg.c_tuition_per_credit);
    DBMS_OUTPUT.PUT_LINE('Status values        : ' || reg_constants_pkg.c_student_active || ' / '
                         || reg_constants_pkg.c_enrollment_active);
    DBMS_OUTPUT.PUT_LINE('Log actions          : ' || reg_constants_pkg.c_act_enroll || ', '
                         || reg_constants_pkg.c_act_enroll_rejected || ', '
                         || reg_constants_pkg.c_act_score || ', '
                         || reg_constants_pkg.c_act_score_rejected || ', '
                         || reg_constants_pkg.c_act_gpa_update);
END;
/

-- ============================================================
-- Compile check: the specification must be VALID, there is no
-- body, and USER_ERRORS must be empty
-- ============================================================
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG'
ORDER BY object_type;

SELECT name, type, line, text
FROM   user_errors
WHERE  name = 'REG_CONSTANTS_PKG';
