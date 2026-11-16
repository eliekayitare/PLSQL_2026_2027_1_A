-- =====================================================================
-- Assignment 5 - Script 02 : reg_constants_pkg (Phase 1)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- =====================================================================
SET SERVEROUTPUT ON
-- ===========================================
-- PACKAGE: reg_constants_pkg
/** Purpose: every fixed value of the Registrar Module, defined once (grade bounds, score rules, GPA formula, tuition
rate, status names, log actions). Specification only: it holds no code, so it needs no body.
Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,c_pass_mark, c_score_min, c_score_max, 
c_score_step, c_gpa_divisor, c_gpa_max, c_gpa_min_500, c_level_500_digit, c_tuition_per_credit, c_currency,
c_status_active, c_student_active, c_enrollment_active,c_log_enroll, c_log_enroll_rejected, c_log_score,
c_log_score_rejected, c_log_gpa_update **/

CREATE OR REPLACE PACKAGE reg_constants_pkg IS

    -- R6: lower bound of each letter grade (below c_grade_d_min = F)
    c_grade_a_min         CONSTANT NUMBER := 90;
    c_grade_b_min         CONSTANT NUMBER := 80;
    c_grade_c_min         CONSTANT NUMBER := 70;
    c_grade_d_min         CONSTANT NUMBER := 60;
    c_pass_mark           CONSTANT NUMBER := 60;

    -- R5: allowed score range and rounding step
    c_score_min           CONSTANT NUMBER := 0;
    c_score_max           CONSTANT NUMBER := 100;
    c_score_step          CONSTANT NUMBER := 0.5;

    -- R7: GPA = average / divisor, never above the maximum
    c_gpa_divisor         CONSTANT NUMBER := 25;
    c_gpa_max             CONSTANT NUMBER := 4;

    -- R4: 500-level courses (first digit of the code) need this GPA
    c_gpa_min_500         CONSTANT NUMBER      := 3.0;
    c_level_500_digit     CONSTANT VARCHAR2(1) := '5';

    -- R10: tuition rate and the currency used when printing amounts
    c_tuition_per_credit  CONSTANT NUMBER      := 150000;
    c_currency            CONSTANT VARCHAR2(3) := 'RWF';

    -- R1, R3: status values used by the module
    c_status_active       CONSTANT VARCHAR2(20) := 'Active';
    c_student_active      CONSTANT VARCHAR2(20) := c_status_active;
    c_enrollment_active   CONSTANT VARCHAR2(20) := c_status_active;

    -- R8: the five REGISTRAR_LOG action names
    c_log_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- ---------------------------------------------------------------------
-- Check: a specification and NO body
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG';

-- ---------------------------------------------------------------------
-- Check: the constants can be read from PL/SQL
-- ---------------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('Grade bounds A/B/C/D : '
        || reg_constants_pkg.c_grade_a_min || ' / ' || reg_constants_pkg.c_grade_b_min
        || ' / ' || reg_constants_pkg.c_grade_c_min || ' / ' || reg_constants_pkg.c_grade_d_min);
    DBMS_OUTPUT.PUT_LINE('Score range / step   : ' || reg_constants_pkg.c_score_min
        || '-' || reg_constants_pkg.c_score_max || ' / ' || reg_constants_pkg.c_score_step);
    DBMS_OUTPUT.PUT_LINE('GPA divisor / max    : ' || reg_constants_pkg.c_gpa_divisor
        || ' / ' || reg_constants_pkg.c_gpa_max);
    DBMS_OUTPUT.PUT_LINE('500-level min GPA    : ' || reg_constants_pkg.c_gpa_min_500);
    DBMS_OUTPUT.PUT_LINE('Tuition per credit   : ' || reg_constants_pkg.c_currency
        || ' ' || reg_constants_pkg.c_tuition_per_credit);
    DBMS_OUTPUT.PUT_LINE('Active status        : ' || reg_constants_pkg.c_status_active);
    DBMS_OUTPUT.PUT_LINE('Log actions          : ' || reg_constants_pkg.c_log_enroll
        || ', ' || reg_constants_pkg.c_log_enroll_rejected || ', ' || reg_constants_pkg.c_log_score
        || ', ' || reg_constants_pkg.c_log_score_rejected  || ', ' || reg_constants_pkg.c_log_gpa_update);
END;
/
