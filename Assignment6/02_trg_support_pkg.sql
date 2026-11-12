/* ============================================================================
   ASSIGNMENT 6 - GUARDING THE REGISTRAR DATA (TRIGGERS)
   Script  : 02_trg_support_pkg.sql   (Phase 1 - error codes, maintenance mode)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared logic for the triggers: error codes and messages,
--           maintenance mode (R10), and the value checks used by R1/R8
-- Public  : error codes  c_err_invalid_student .. c_err_gpa_too_low
--           values       c_status_inactive, c_status_suspended,
--                        c_status_graduated, c_enroll_dropped
--           raise_error, set_maintenance_mode, is_maintenance_mode,
--           is_valid_email, is_valid_student_status
-- Private : message_for (standard text per code), g_maintenance (flag)
-- Uses    : reg_constants_pkg
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PACKAGE trg_support_pkg
IS
  -- Error codes (one per error in the rules table)
  c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;   -- R1
  c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;   -- R3
  c_err_course_full         CONSTANT PLS_INTEGER := -20103;   -- R4
  c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;   -- R5
  c_err_grade_change        CONSTANT PLS_INTEGER := -20105;   -- R6
  c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;   -- R9
  c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;   -- R9
  c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;   -- R10
  c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;   -- R11

  -- Status values used by the triggers ('Active' is in reg_constants_pkg)
  c_status_inactive         CONSTANT VARCHAR2(20) := 'Inactive';
  c_status_suspended        CONSTANT VARCHAR2(20) := 'Suspended';
  c_status_graduated        CONSTANT VARCHAR2(20) := 'Graduated';
  c_enroll_dropped          CONSTANT VARCHAR2(20) := 'Dropped';

  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL);

  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);
  FUNCTION  is_maintenance_mode RETURN BOOLEAN;

  FUNCTION is_valid_email          (p_email  IN VARCHAR2) RETURN BOOLEAN;
  FUNCTION is_valid_student_status (p_status IN VARCHAR2) RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg
IS
  -- Private flag for R10; only set_maintenance_mode can change it.
  g_maintenance BOOLEAN := FALSE;

  -- -------------------------------------------------------------------------
  -- message_for  (PRIVATE)
  -- Purpose : standard text for an error code
  -- Params  : p_code IN PLS_INTEGER
  -- Returns : VARCHAR2
  -- -------------------------------------------------------------------------
  FUNCTION message_for (p_code IN PLS_INTEGER) RETURN VARCHAR2
  IS
  BEGIN
    RETURN CASE p_code
             WHEN c_err_invalid_student    THEN 'Invalid student data'
             WHEN c_err_student_not_active THEN 'Student is not active'
             WHEN c_err_course_full        THEN 'Course is full'
             WHEN c_err_invalid_score      THEN 'Invalid score'
             WHEN c_err_grade_change       THEN 'Grade can only change through the score'
             WHEN c_err_course_in_use      THEN 'Course is in use'
             WHEN c_err_capacity_too_low   THEN 'Capacity too low'
             WHEN c_err_maintenance_mode   THEN 'Enrollments are in maintenance mode'
             WHEN c_err_gpa_too_low        THEN 'GPA too low for a 500-level course'
             ELSE                               'Registrar rule violated'
           END;
  END message_for;

  -- -------------------------------------------------------------------------
  -- raise_error
  -- Purpose : raises an application error with the standard message format
  --           '<standard text>: <detail>'
  -- Params  : p_code IN PLS_INTEGER (one of the c_err_ constants)
  --           p_detail IN VARCHAR2 DEFAULT NULL
  -- -------------------------------------------------------------------------
  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL)
  IS
  BEGIN
    RAISE_APPLICATION_ERROR(p_code,
      message_for(p_code) || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END);
  END raise_error;

  -- -------------------------------------------------------------------------
  -- set_maintenance_mode / is_maintenance_mode
  -- Purpose : switch and read the maintenance flag (R10)
  -- Params  : p_on IN BOOLEAN (NULL is treated as FALSE)
  -- -------------------------------------------------------------------------
  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN)
  IS
  BEGIN
    g_maintenance := NVL(p_on, FALSE);
  END set_maintenance_mode;

  FUNCTION is_maintenance_mode RETURN BOOLEAN
  IS
  BEGIN
    RETURN g_maintenance;
  END is_maintenance_mode;

  -- -------------------------------------------------------------------------
  -- is_valid_email
  -- Purpose : R1 - an e-mail must contain '@' and a '.' after it
  --           (NULL is allowed: the column is optional)
  -- Params  : p_email IN VARCHAR2
  -- Returns : BOOLEAN
  -- -------------------------------------------------------------------------
  FUNCTION is_valid_email (p_email IN VARCHAR2) RETURN BOOLEAN
  IS
    v_at PLS_INTEGER := INSTR(p_email, '@');
  BEGIN
    IF p_email IS NULL THEN
      RETURN TRUE;
    END IF;
    RETURN v_at > 0 AND INSTR(p_email, '.', v_at + 1) > 0;
  END is_valid_email;

  -- -------------------------------------------------------------------------
  -- is_valid_student_status
  -- Purpose : R1 - status must be Active, Inactive, Suspended or Graduated
  -- Params  : p_status IN VARCHAR2
  -- Returns : BOOLEAN
  -- -------------------------------------------------------------------------
  FUNCTION is_valid_student_status (p_status IN VARCHAR2) RETURN BOOLEAN
  IS
  BEGIN
    RETURN p_status IN (reg_constants_pkg.c_student_active, c_status_inactive,
                        c_status_suspended, c_status_graduated);
  END is_valid_student_status;
END trg_support_pkg;
/

SHOW ERRORS

-- ============================================================================
-- Phase 1 test (before any trigger exists)
-- ============================================================================
DECLARE
  PROCEDURE try_code (p_code IN PLS_INTEGER, p_detail IN VARCHAR2) IS
  BEGIN
    trg_support_pkg.raise_error(p_code, p_detail);
    DBMS_OUTPUT.PUT_LINE('FAIL: no error raised for ' || p_code);
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = p_code
                                THEN '  PASS: SQLCODE equals the constant ' || p_code
                                ELSE '  FAIL: expected ' || p_code END);
  END try_code;
BEGIN
  -- 1st code, in its own inner block
  BEGIN
    try_code(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
  END;
  -- 2nd code, in its own inner block
  BEGIN
    try_code(trg_support_pkg.c_err_gpa_too_low, 'student 1016 has GPA 2.7, CS501 needs 3');
  END;

  -- Maintenance flag starts FALSE and can only change through the procedure
  DBMS_OUTPUT.PUT_LINE('Maintenance mode at start : '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(TRUE);
  DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(TRUE)  : '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(FALSE);
  DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(FALSE) : '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);

  -- Assignment 5 helpers still work
  DBMS_OUTPUT.PUT_LINE('reg_util_pkg.letter_grade(87.5) = ' || reg_util_pkg.letter_grade(87.5));
  DBMS_OUTPUT.PUT_LINE('reg_util_pkg.letter_grade(59.5) = ' || reg_util_pkg.letter_grade(59.5));
  DBMS_OUTPUT.PUT_LINE('reg_util_pkg.round_score(87.3)  = ' || reg_util_pkg.round_score(87.3));
  DBMS_OUTPUT.PUT_LINE('reg_util_pkg.round_score(74.75) = ' || reg_util_pkg.round_score(74.75));
END;
/
