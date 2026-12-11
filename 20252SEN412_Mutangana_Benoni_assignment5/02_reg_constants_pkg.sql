-- ============================================================
-- AUCA - INSY 8311 Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
--
-- File   : 02_reg_constants_pkg.sql
-- Phase  : 1 - reg_constants_pkg (specification only)
-- Author : Mutangana Benoni | ID: 20252SEN412
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : the single place where every fixed value of the
--           Registrar Module is defined (rules R1-R10). No other
--           package of the module may type one of these values.
-- Public  : grade boundaries and labels (c_grade_*),
--           pass mark (c_pass_mark),
--           score range and rounding step (c_score_min,
--           c_score_max, c_score_step),
--           GPA formula (c_gpa_divisor, c_gpa_max),
--           500-level rule (c_level_senior, c_min_gpa_senior),
--           tuition (c_tuition_per_credit, c_currency_code),
--           status values (c_status_active),
--           log action names (c_action_*),
--           rejection reasons (c_reason_*)
-- Private : none - this package has no body at all, because it
--           declares nothing that needs an implementation.
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg
IS
    ---------------------------------------------------------------
    -- R6: lower bound of each letter grade, and the labels
    ---------------------------------------------------------------
    c_grade_a_min        CONSTANT NUMBER       := 90;
    c_grade_b_min        CONSTANT NUMBER       := 80;
    c_grade_c_min        CONSTANT NUMBER       := 70;
    c_grade_d_min        CONSTANT NUMBER       := 60;

    c_grade_a            CONSTANT VARCHAR2(1)  := 'A';
    c_grade_b            CONSTANT VARCHAR2(1)  := 'B';
    c_grade_c            CONSTANT VARCHAR2(1)  := 'C';
    c_grade_d            CONSTANT VARCHAR2(1)  := 'D';
    c_grade_f            CONSTANT VARCHAR2(1)  := 'F';

    -- The pass mark is the lower bound of the lowest passing grade
    -- (D), so it is derived from c_grade_d_min instead of retyped.
    c_pass_mark          CONSTANT NUMBER       := c_grade_d_min;

    ---------------------------------------------------------------
    -- R5: valid score range and the rounding step
    ---------------------------------------------------------------
    c_score_min          CONSTANT NUMBER       := 0;
    c_score_max          CONSTANT NUMBER       := 100;
    c_score_step         CONSTANT NUMBER       := 0.5;

    ---------------------------------------------------------------
    -- R7: the GPA formula
    ---------------------------------------------------------------
    c_gpa_divisor        CONSTANT NUMBER       := 25;
    c_gpa_max            CONSTANT NUMBER       := 4;
    c_gpa_scale          CONSTANT NUMBER       := 2;   -- decimal places

    ---------------------------------------------------------------
    -- R4: 500-level courses need a minimum GPA
    ---------------------------------------------------------------
    c_level_senior       CONSTANT NUMBER       := 500;
    c_min_gpa_senior     CONSTANT NUMBER       := 3.0;

    ---------------------------------------------------------------
    -- R10: tuition
    ---------------------------------------------------------------
    c_tuition_per_credit CONSTANT NUMBER       := 150000;
    c_currency_code      CONSTANT VARCHAR2(3)  := 'RWF';

    ---------------------------------------------------------------
    -- R1, R3: the status values this module recognises
    ---------------------------------------------------------------
    c_status_active      CONSTANT VARCHAR2(20) := 'Active';

    ---------------------------------------------------------------
    -- R8: the five log action names
    ---------------------------------------------------------------
    c_action_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_action_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_action_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_action_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_action_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

    ---------------------------------------------------------------
    -- The eligibility answers of can_enroll. They are part of the
    -- agreed interface (the lecturer's test matrix expects these
    -- exact words), so they belong here and not inside the body.
    ---------------------------------------------------------------
    c_ok                     CONSTANT VARCHAR2(30) := 'OK';
    c_reason_no_student      CONSTANT VARCHAR2(30) := 'STUDENT NOT FOUND';
    c_reason_not_active      CONSTANT VARCHAR2(30) := 'STUDENT NOT ACTIVE';
    c_reason_no_course       CONSTANT VARCHAR2(30) := 'COURSE NOT FOUND';
    c_reason_duplicate       CONSTANT VARCHAR2(30) := 'ALREADY ENROLLED';
    c_reason_course_full     CONSTANT VARCHAR2(30) := 'COURSE FULL';
    c_reason_gpa_too_low     CONSTANT VARCHAR2(30) := 'GPA TOO LOW';

END reg_constants_pkg;
/

PROMPT
PROMPT --- Compilation status of reg_constants_pkg

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REG_CONSTANTS_PKG'
 ORDER BY object_type;

SHOW ERRORS PACKAGE reg_constants_pkg

PROMPT
PROMPT --- Proof that the constants are visible to other PL/SQL code
PROMPT --- (a package constant is a PL/SQL object, so it is read in a
PROMPT ---  PL/SQL block, not directly in a SELECT list)

-- Nothing is declared locally: every value comes from the constants
-- package, which is the whole point of Phase 1.
BEGIN
    DBMS_OUTPUT.PUT_LINE('Grade bounds   : A>=' || reg_constants_pkg.c_grade_a_min ||
                         ' B>=' || reg_constants_pkg.c_grade_b_min ||
                         ' C>=' || reg_constants_pkg.c_grade_c_min ||
                         ' D>=' || reg_constants_pkg.c_grade_d_min);
    DBMS_OUTPUT.PUT_LINE('Pass mark      : ' || reg_constants_pkg.c_pass_mark);
    DBMS_OUTPUT.PUT_LINE('Score range    : ' || reg_constants_pkg.c_score_min ||
                         ' to ' || reg_constants_pkg.c_score_max ||
                         ', step ' || reg_constants_pkg.c_score_step);
    DBMS_OUTPUT.PUT_LINE('GPA formula    : average / ' || reg_constants_pkg.c_gpa_divisor ||
                         ', max ' || reg_constants_pkg.c_gpa_max ||
                         ', ' || reg_constants_pkg.c_gpa_scale || ' decimals');
    DBMS_OUTPUT.PUT_LINE('500-level rule : level ' || reg_constants_pkg.c_level_senior ||
                         ' needs GPA ' || reg_constants_pkg.c_min_gpa_senior);
    DBMS_OUTPUT.PUT_LINE('Tuition        : ' || reg_constants_pkg.c_currency_code ||
                         ' ' || reg_constants_pkg.c_tuition_per_credit || ' per credit');
    DBMS_OUTPUT.PUT_LINE('Active status  : ' || reg_constants_pkg.c_status_active);
    DBMS_OUTPUT.PUT_LINE('Log actions    : ' || reg_constants_pkg.c_action_enroll || ', ' ||
                         reg_constants_pkg.c_action_enroll_rejected || ', ' ||
                         reg_constants_pkg.c_action_score || ', ' ||
                         reg_constants_pkg.c_action_score_rejected || ', ' ||
                         reg_constants_pkg.c_action_gpa_update);
END;
/

PROMPT
PROMPT ============================================================
PROMPT END OF PHASE 1
PROMPT ============================================================
