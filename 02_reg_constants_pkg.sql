/*
PACKAGE : reg_constants_pkg
Purpose : Business rule constants for Registrar Module 2.0 (R1-R10)
Public  : grade bounds, pass mark, score range/step, GPA constants,
          tuition rate, status values, log action names
Author  : Eric Kayihura  ID: 29719
*/
CREATE OR REPLACE PACKAGE reg_constants_pkg IS

    -- Letter grade lower bounds and pass mark (Rule R6)
    c_grade_a_min           CONSTANT NUMBER       := 90;
    c_grade_b_min           CONSTANT NUMBER       := 80;
    c_grade_c_min           CONSTANT NUMBER       := 70;
    c_grade_d_min           CONSTANT NUMBER       := 60;
    c_pass_mark             CONSTANT NUMBER       := 60;

    -- Score range and half-point rounding step (Rule R5)
    c_score_min             CONSTANT NUMBER       := 0;
    c_score_max             CONSTANT NUMBER       := 100;
    c_round_step            CONSTANT NUMBER       := 0.5;

    -- GPA divisor, max GPA, and 500-level prerequisite (Rules R4, R7)
    c_gpa_divisor           CONSTANT NUMBER       := 25;
    c_gpa_max               CONSTANT NUMBER(3,2)  := 4.00;
    c_500_level_min_gpa     CONSTANT NUMBER(3,2)  := 3.00;
    c_500_level_prefix      CONSTANT VARCHAR2(1)  := '5';

    -- Tuition fee per credit in RWF (Rule R10)
    c_tuition_per_credit    CONSTANT NUMBER       := 150000;

    -- Active status value (Rules R1, R3, R10)
    c_status_active         CONSTANT VARCHAR2(20) := 'Active';

    -- Audit log action names for REGISTRAR_LOG (Rule R8)
    c_log_enroll            CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected   CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score             CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected    CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update        CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- Verification
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG';

SET SERVEROUTPUT ON;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Tuition per credit : RWF ' || reg_constants_pkg.c_tuition_per_credit);
    DBMS_OUTPUT.PUT_LINE('Grade A min score  : ' || reg_constants_pkg.c_grade_a_min);
    DBMS_OUTPUT.PUT_LINE('Active status      : ' || reg_constants_pkg.c_status_active);
END;
/