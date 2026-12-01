-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : every fixed value of the Registrar Module, defined once
--           (specification only - no body, because constants need none)
-- Public  : grade bounds, score range and step, GPA divisor and maximum,
--           500-level GPA minimum, tuition per credit, status values,
--           log action names
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg IS

  -- Letter grades (R6): lower bound of each grade
  c_grade_a_min        CONSTANT NUMBER := 90;
  c_grade_b_min        CONSTANT NUMBER := 80;
  c_grade_c_min        CONSTANT NUMBER := 70;
  c_grade_d_min        CONSTANT NUMBER := 60;
  c_pass_mark          CONSTANT NUMBER := 60;

  -- Score range and rounding step (R5)
  c_score_min          CONSTANT NUMBER := 0;
  c_score_max          CONSTANT NUMBER := 100;
  c_score_step         CONSTANT NUMBER := 0.5;

  -- GPA (R7, R4)
  c_gpa_divisor        CONSTANT NUMBER := 25;
  c_gpa_max            CONSTANT NUMBER := 4;
  c_min_gpa_500        CONSTANT NUMBER := 3.0;
  c_advanced_digit     CONSTANT VARCHAR2(1) := '5';   -- first digit of a 500-level code, e.g. CS501

  -- Tuition (R10), in RWF per credit
  c_tuition_per_credit CONSTANT NUMBER := 150000;

  -- Status values (R1, R3)
  c_student_active     CONSTANT VARCHAR2(20) := 'Active';
  c_enrollment_active  CONSTANT VARCHAR2(20) := 'Active';

  -- REGISTRAR_LOG action names (R8)
  c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS PACKAGE reg_constants_pkg

-- ---------------------------------------------------------------------
-- Test: read the constants and show the package has a spec but no body
-- ---------------------------------------------------------------------
BEGIN
  DBMS_OUTPUT.PUT_LINE('Grade A from ' || reg_constants_pkg.c_grade_a_min);
  DBMS_OUTPUT.PUT_LINE('Score range ' || reg_constants_pkg.c_score_min || ' - ' ||
                       reg_constants_pkg.c_score_max || ', step ' || reg_constants_pkg.c_score_step);
  DBMS_OUTPUT.PUT_LINE('GPA divisor ' || reg_constants_pkg.c_gpa_divisor ||
                       ', max ' || reg_constants_pkg.c_gpa_max);
  DBMS_OUTPUT.PUT_LINE('Tuition per credit RWF ' ||
                       TO_CHAR(reg_constants_pkg.c_tuition_per_credit, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Log action: ' || reg_constants_pkg.c_act_enroll_rejected);
END;
/

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG';

