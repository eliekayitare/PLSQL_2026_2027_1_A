-- ===========================================
-- PACKAGE : reg_constants_pkg (specification only, no body)
-- Purpose : every fixed value of the Registrar Module, defined once
--           (grade boundaries, score range, GPA formula, tuition rate,
--            status names, log action names)
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_score_min, c_score_max, c_score_step,
--           c_gpa_divisor, c_gpa_max, c_min_gpa_500_level, c_advanced_level,
--           c_tuition_per_credit, c_student_active, c_enroll_active,
--           c_act_enroll, c_act_enroll_rejected, c_act_score,
--           c_act_score_rejected, c_act_gpa_update
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

  c_grade_a_min  CONSTANT NUMBER := 90;
  c_grade_b_min  CONSTANT NUMBER := 80;
  c_grade_c_min  CONSTANT NUMBER := 70;
  c_grade_d_min  CONSTANT NUMBER := 60;

  c_pass_mark    CONSTANT NUMBER := 60;

  c_score_min    CONSTANT NUMBER := 0;
  c_score_max    CONSTANT NUMBER := 100;
  c_score_step   CONSTANT NUMBER := 0.5;

  c_gpa_divisor  CONSTANT NUMBER := 25;
  c_gpa_max      CONSTANT NUMBER := 4;

  c_min_gpa_500_level  CONSTANT NUMBER := 3.0;
  c_advanced_level     CONSTANT NUMBER := 500;

  c_tuition_per_credit CONSTANT NUMBER := 150000;

  c_student_active CONSTANT VARCHAR2(20) := 'Active';
  c_enroll_active  CONSTANT VARCHAR2(20) := 'Active';

  c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS PACKAGE reg_constants_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG'
ORDER BY object_type;

BEGIN
  DBMS_OUTPUT.PUT_LINE('Grade A/B/C/D minimum : ' ||
    reg_constants_pkg.c_grade_a_min || '/' || reg_constants_pkg.c_grade_b_min || '/' ||
    reg_constants_pkg.c_grade_c_min || '/' || reg_constants_pkg.c_grade_d_min);
  DBMS_OUTPUT.PUT_LINE('Pass mark             : ' || reg_constants_pkg.c_pass_mark);
  DBMS_OUTPUT.PUT_LINE('Score range / step    : ' || reg_constants_pkg.c_score_min || ' to ' ||
    reg_constants_pkg.c_score_max || ' step ' || reg_constants_pkg.c_score_step);
  DBMS_OUTPUT.PUT_LINE('GPA divisor / maximum : ' || reg_constants_pkg.c_gpa_divisor || ' / ' ||
    reg_constants_pkg.c_gpa_max);
  DBMS_OUTPUT.PUT_LINE('Min GPA 500-level     : ' || reg_constants_pkg.c_min_gpa_500_level ||
    ' (course level from ' || reg_constants_pkg.c_advanced_level || ')');
  DBMS_OUTPUT.PUT_LINE('Tuition per credit    : ' || reg_constants_pkg.c_tuition_per_credit);
  DBMS_OUTPUT.PUT_LINE('Student / enrollment status : ' || reg_constants_pkg.c_student_active ||
    ' / ' || reg_constants_pkg.c_enroll_active);
  DBMS_OUTPUT.PUT_LINE('Log actions           : ' || reg_constants_pkg.c_act_enroll || ', ' ||
    reg_constants_pkg.c_act_enroll_rejected || ', ' || reg_constants_pkg.c_act_score || ', ' ||
    reg_constants_pkg.c_act_score_rejected || ', ' || reg_constants_pkg.c_act_gpa_update);
END;
/