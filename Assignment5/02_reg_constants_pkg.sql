-- =====================================================================
-- PACKAGE : reg_constants_pkg
-- Purpose : the single place where every fixed value of the Registrar
--           Module is defined (rules R1-R10). Specification only, no body.
-- Public  : grade boundaries   c_grade_a_min .. c_grade_d_min, c_pass_mark
--           grade letters      c_letter_a .. c_letter_f
--           score rules        c_score_min, c_score_max, c_score_step
--           GPA rules          c_gpa_divisor, c_gpa_max, c_gpa_decimals,
--                              c_min_gpa_500_level, c_level_500_min,
--                              c_level_500_max
--           tuition            c_tuition_per_credit, c_currency
--           status values      c_status_active, c_enroll_active
--           log actions        c_act_enroll, c_act_enroll_rejected,
--                              c_act_score, c_act_score_rejected,
--                              c_act_gpa_update
--           other text         c_unknown_student
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- =====================================================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- R6: lower bound of each letter grade, and the pass mark
    c_grade_a_min        CONSTANT NUMBER := 90;
    c_grade_b_min        CONSTANT NUMBER := 80;
    c_grade_c_min        CONSTANT NUMBER := 70;
    c_grade_d_min        CONSTANT NUMBER := 60;
    c_pass_mark          CONSTANT NUMBER := 60;

    -- R6: the letters themselves
    c_letter_a           CONSTANT VARCHAR2(1) := 'A';
    c_letter_b           CONSTANT VARCHAR2(1) := 'B';
    c_letter_c           CONSTANT VARCHAR2(1) := 'C';
    c_letter_d           CONSTANT VARCHAR2(1) := 'D';
    c_letter_f           CONSTANT VARCHAR2(1) := 'F';

    -- R5: score range and rounding step
    c_score_min          CONSTANT NUMBER := 0;
    c_score_max          CONSTANT NUMBER := 100;
    c_score_step         CONSTANT NUMBER := 0.5;

    -- R7: GPA formula
    c_gpa_divisor        CONSTANT NUMBER := 25;
    c_gpa_max            CONSTANT NUMBER := 4;
    c_gpa_decimals       CONSTANT PLS_INTEGER := 2;

    -- R4: 500-level courses need a minimum GPA
    c_min_gpa_500_level  CONSTANT NUMBER := 3.0;
    c_level_500_min      CONSTANT NUMBER := 500;
    c_level_500_max      CONSTANT NUMBER := 599;

    -- R10: tuition
    c_tuition_per_credit CONSTANT NUMBER := 150000;
    c_currency           CONSTANT VARCHAR2(3) := 'RWF';

    -- R1 / R3 / R10: status values used by the module
    c_status_active      CONSTANT VARCHAR2(20) := 'Active';   -- STUDENTS.status
    c_enroll_active      CONSTANT VARCHAR2(20) := 'Active';   -- ENROLLMENTS.status

    -- R8: the five log action names
    c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

    -- text returned by reg_util_pkg.student_name when the id is unknown
    c_unknown_student    CONSTANT VARCHAR2(30) := 'Unknown student';

END reg_constants_pkg;
/

SHOW ERRORS PACKAGE reg_constants_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG';
