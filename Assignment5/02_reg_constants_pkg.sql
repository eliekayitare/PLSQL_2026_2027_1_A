SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : defines every fixed value of the Registrar Module once (R1-R10)
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min, c_pass_mark,
--           c_min_score, c_max_score, c_round_step, c_gpa_divisor, c_gpa_max,
--           c_gpa_decimals, c_min_gpa_500, c_advanced_level, c_tuition_per_credit,
--           c_student_active, c_enrollment_active, c_act_enroll, c_act_enroll_rejected,
--           c_act_score, c_act_score_rejected, c_act_gpa_update
-- Body    : none - the package only holds constants
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- c_gpa_decimals (the 2 decimals of R7) and c_advanced_level (the level digit '5' of R4)
-- are two additions: they are fixed values of the rules too, so they live here as well.
CREATE OR REPLACE PACKAGE reg_constants_pkg IS
    -- R6: lower bound of each letter grade (anything below the D bound is an F)
    c_grade_a_min         CONSTANT NUMBER       := 90;
    c_grade_b_min         CONSTANT NUMBER       := 80;
    c_grade_c_min         CONSTANT NUMBER       := 70;
    c_grade_d_min         CONSTANT NUMBER       := 60;
    c_pass_mark           CONSTANT NUMBER       := 60;

    -- R5: valid score range and rounding step
    c_min_score           CONSTANT NUMBER       := 0;
    c_max_score           CONSTANT NUMBER       := 100;
    c_round_step          CONSTANT NUMBER       := 0.5;

    -- R7: GPA = average score / divisor, rounded, never above the maximum
    c_gpa_divisor         CONSTANT NUMBER       := 25;
    c_gpa_max             CONSTANT NUMBER       := 4;
    c_gpa_decimals        CONSTANT NUMBER       := 2;

    -- R4: 500-level courses need this GPA
    c_min_gpa_500         CONSTANT NUMBER       := 3.0;
    c_advanced_level      CONSTANT VARCHAR2(1)  := '5';

    -- R10: tuition per credit in RWF
    c_tuition_per_credit  CONSTANT NUMBER       := 150000;

    -- R1 and R3: status values used by the module
    c_student_active      CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active   CONSTANT VARCHAR2(20) := 'Active';

    -- R8: the five action names allowed in REGISTRAR_LOG
    c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/

-- Test: package constants cannot be read directly in a SELECT, so a PL/SQL block prints them.
BEGIN
    DBMS_OUTPUT.PUT_LINE('Grade bounds : A ' || reg_constants_pkg.c_grade_a_min
        || ', B ' || reg_constants_pkg.c_grade_b_min
        || ', C ' || reg_constants_pkg.c_grade_c_min
        || ', D ' || reg_constants_pkg.c_grade_d_min);
    DBMS_OUTPUT.PUT_LINE('Score range  : ' || reg_constants_pkg.c_min_score || ' to '
        || reg_constants_pkg.c_max_score || ', step ' || reg_constants_pkg.c_round_step);
    DBMS_OUTPUT.PUT_LINE('GPA          : divisor ' || reg_constants_pkg.c_gpa_divisor
        || ', maximum ' || reg_constants_pkg.c_gpa_max);
    DBMS_OUTPUT.PUT_LINE('Tuition      : RWF ' || reg_constants_pkg.c_tuition_per_credit || ' per credit');
    DBMS_OUTPUT.PUT_LINE('Status       : ' || reg_constants_pkg.c_student_active);
END;
/
