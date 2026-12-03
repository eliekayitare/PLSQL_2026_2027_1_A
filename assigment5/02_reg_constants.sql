-- =====================================================================
-- Assignment 5 - Script 02: reg_constants_pkg (Phase 1)
-- Author : Shumbusho Benjamin B | ID: 28841
-- =====================================================================
SET SERVEROUTPUT ON

-- =====================================================================
-- PACKAGE: reg_constants_pkg
-- Stores shared rules and labels for the Registrar module—grade cutoffs,
-- score bounds, GPA calculation settings, tuition pricing, active status
-- labels, and audit action codes. Only a specification is needed here.
-- =====================================================================
CREATE OR REPLACE PACKAGE reg_constants_pkg IS

    -- R6: minimum score required for each letter grade (below 60 is F)
    c_grade_a_min         CONSTANT NUMBER := 90;
    c_grade_b_min         CONSTANT NUMBER := 80;
    c_grade_c_min         CONSTANT NUMBER := 70;
    c_grade_d_min         CONSTANT NUMBER := 60;
    c_pass_mark           CONSTANT NUMBER := 60;

    -- R5: allowed score range and rounding step
    c_score_min           CONSTANT NUMBER := 0;
    c_score_max           CONSTANT NUMBER := 100;
    c_score_step          CONSTANT NUMBER := 0.5;

    -- R7: GPA scale divisor and maximum cap
    c_gpa_divisor         CONSTANT NUMBER := 25;
    c_gpa_max             CONSTANT NUMBER := 4;

    -- R4: GPA threshold and prefix for 500-level courses
    c_gpa_min_500         CONSTANT NUMBER      := 3.0;
    c_level_500_digit     CONSTANT VARCHAR2(1) := '5';

    -- R10: tuition fee per credit and currency code
    c_tuition_per_credit  CONSTANT NUMBER      := 150000;
    c_currency            CONSTANT VARCHAR2(3) := 'RWF';

    -- R1, R3: active status label used for students and enrollments
    c_status_active       CONSTANT VARCHAR2(20) := 'Active';
    c_student_active      CONSTANT VARCHAR2(20) := c_status_active;
    c_enrollment_active   CONSTANT VARCHAR2(20) := c_status_active;

    -- R8: permitted action names recorded in REGISTRAR_LOG
    c_log_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- Confirm package specification creation
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG';

-- Display constant values to confirm they are accessible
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
