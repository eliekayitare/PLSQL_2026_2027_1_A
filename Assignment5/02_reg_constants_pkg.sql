-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Holds every fixed value used by the
--           Registrar Module as named constants.
--           Specification only - no body needed
--           because constants require no code.
-- Public  : All constants (all names start c_)
-- Author  : Melissa | ID: 28478
-- ===========================================
-- README ANSWER 1:
-- This package has no body because it contains
-- only constants declared in the specification.
-- A package body is only required when the spec
-- declares cursors, variables or subprograms that
-- need an implementation. Constants are fully
-- defined by their value in the spec, so there is
-- nothing left for a body to implement.
--
-- If the tuition rate changed next year, only the
-- constant c_tuition_per_credit in this package
-- would need to be edited and recompiled. Because
-- reg_util_pkg, registrar_pkg and report_pkg all
-- reference reg_constants_pkg, Oracle would mark
-- their bodies as INVALID and recompile them
-- automatically the next time they are called.
-- No code inside those packages would need to
-- change at all.
-- ===========================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- ── Grade lower bounds (R6) ──────────────────
    c_grade_a       CONSTANT NUMBER := 90;    -- score >= 90  → A
    c_grade_b       CONSTANT NUMBER := 80;    -- score >= 80  → B
    c_grade_c       CONSTANT NUMBER := 70;    -- score >= 70  → C
    c_grade_d       CONSTANT NUMBER := 60;    -- score >= 60  → D
    c_pass_mark     CONSTANT NUMBER := 60;    -- below this   → F

    -- ── Score range and rounding (R5) ───────────
    c_score_min     CONSTANT NUMBER := 0;
    c_score_max     CONSTANT NUMBER := 100;
    c_round_step    CONSTANT NUMBER := 0.5;   -- round to nearest 0.5

    -- ── GPA formula (R7) ────────────────────────
    c_gpa_divisor   CONSTANT NUMBER := 25;    -- GPA = avg_score / 25
    c_gpa_max       CONSTANT NUMBER := 4.00;  -- cap at 4.00

    -- ── 500-level course GPA requirement (R4) ───
    c_gpa_min_500   CONSTANT NUMBER := 3.0;

    -- ── Tuition rate (R10) ──────────────────────
    c_tuition_per_credit CONSTANT NUMBER := 150000; -- RWF per credit

    -- ── Status values ────────────────────────────
    c_status_active     CONSTANT VARCHAR2(10) := 'Active';
    c_enroll_status     CONSTANT VARCHAR2(10) := 'Active';

    -- ── Log action names (R8) ────────────────────
    c_log_enroll        CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rej    CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score         CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rej     CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update    CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- Confirm it compiled
PROMPT === reg_constants_pkg status ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REG_CONSTANTS_PKG'
 ORDER BY object_type;

-- Quick sanity check - print a few constants
PROMPT === Constants spot check ===
BEGIN
    DBMS_OUTPUT.PUT_LINE('Grade A lower bound  : ' || reg_constants_pkg.c_grade_a);
    DBMS_OUTPUT.PUT_LINE('Tuition per credit   : ' || reg_constants_pkg.c_tuition_per_credit);
    DBMS_OUTPUT.PUT_LINE('GPA divisor          : ' || reg_constants_pkg.c_gpa_divisor);
    DBMS_OUTPUT.PUT_LINE('Score min / max      : '
        || reg_constants_pkg.c_score_min || ' / ' || reg_constants_pkg.c_score_max);
    DBMS_OUTPUT.PUT_LINE('500-level GPA min    : ' || reg_constants_pkg.c_gpa_min_500);
END;
/
