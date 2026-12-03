-- =====================================================================
-- INSY 8311 - Assignment 6 : Guarding the Registrar Data (Triggers)
-- Script  : 02_trg_support_pkg.sql   (Phase 1)
-- Author  : Umubyeyi Alida | ID: 26459
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200

-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared logic for the triggers: error codes and messages,
--           maintenance mode, status values and small validators
-- Public  : error codes  c_err_invalid_student .. c_err_gpa_too_low
--           statuses     c_status_inactive, c_status_suspended,
--                        c_status_graduated, c_status_dropped
--           raise_error, set_maintenance_mode, is_maintenance_mode,
--           is_valid_email, is_valid_status
-- Private : g_maintenance_mode (flag), error_text (standard messages)
-- Uses    : reg_constants_pkg (c_status_active, c_enrollment_active)
-- Rules   : R1-R11 (messages), R10 (maintenance mode)
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
-- Note: the brief prints 20103 and 20106 without the minus sign. Codes
-- for RAISE_APPLICATION_ERROR must be between -20999 and -20000, and the
-- rules table lists -20103 / -20106, so the negative values are used.
CREATE OR REPLACE PACKAGE trg_support_pkg
IS
   -- error codes (one per error in the rules table)
   c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;   -- R1
   c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;   -- R3
   c_err_course_full         CONSTANT PLS_INTEGER := -20103;   -- R4
   c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;   -- R5
   c_err_grade_change        CONSTANT PLS_INTEGER := -20105;   -- R6
   c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;   -- R9
   c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;   -- R9
   c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;   -- R10
   c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;   -- R11

   -- status values used by the triggers ('Active' comes from reg_constants_pkg)
   c_status_inactive   CONSTANT VARCHAR2(20) := 'Inactive';
   c_status_suspended  CONSTANT VARCHAR2(20) := 'Suspended';
   c_status_graduated  CONSTANT VARCHAR2(20) := 'Graduated';
   c_status_dropped    CONSTANT VARCHAR2(20) := 'Dropped';      -- enrollments (R8)

   PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL);

   PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);

   FUNCTION is_maintenance_mode RETURN BOOLEAN;

   FUNCTION is_valid_email (p_email IN VARCHAR2) RETURN BOOLEAN;

   FUNCTION is_valid_status (p_status IN VARCHAR2) RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg
IS
   -- private flag: can only be changed through set_maintenance_mode
   g_maintenance_mode BOOLEAN := FALSE;

   -- -------------------------------------------
   -- error_text  (PRIVATE)
   -- Purpose : standard message for each error code
   -- Params  : p_code IN PLS_INTEGER
   -- Returns : VARCHAR2
   -- -------------------------------------------
   FUNCTION error_text (p_code IN PLS_INTEGER) RETURN VARCHAR2
   IS
   BEGIN
      RETURN CASE p_code
         WHEN c_err_invalid_student    THEN 'Invalid student data'
         WHEN c_err_student_not_active THEN 'Student is not active'
         WHEN c_err_course_full        THEN 'Course is full'
         WHEN c_err_invalid_score      THEN 'Invalid score'
         WHEN c_err_grade_change       THEN 'Grade cannot be changed without the score'
         WHEN c_err_course_in_use      THEN 'Course is in use'
         WHEN c_err_capacity_too_low   THEN 'Capacity too low'
         WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on, enrollments are locked'
         WHEN c_err_gpa_too_low        THEN 'GPA too low for a 500-level course'
         ELSE 'Registrar rule violated'
      END;
   END error_text;

   -- -------------------------------------------
   -- raise_error
   -- Purpose : RAISE_APPLICATION_ERROR with '<standard text>: <detail>'
   -- Params  : p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL
   -- -------------------------------------------
   PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL)
   IS
   BEGIN
      RAISE_APPLICATION_ERROR(
         p_code,
         error_text(p_code) || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END);
   END raise_error;

   -- -------------------------------------------
   -- set_maintenance_mode / is_maintenance_mode   (R10)
   -- -------------------------------------------
   PROCEDURE set_maintenance_mode (p_on IN BOOLEAN)
   IS
   BEGIN
      g_maintenance_mode := NVL(p_on, FALSE);
   END set_maintenance_mode;

   FUNCTION is_maintenance_mode RETURN BOOLEAN
   IS
   BEGIN
      RETURN g_maintenance_mode;
   END is_maintenance_mode;

   -- -------------------------------------------
   -- is_valid_email   (R1)
   -- Purpose : TRUE if the e-mail has an '@' and a '.' after it
   --           (NULL e-mail is allowed: the column is optional)
   -- -------------------------------------------
   FUNCTION is_valid_email (p_email IN VARCHAR2) RETURN BOOLEAN
   IS
      v_at PLS_INTEGER;
   BEGIN
      IF p_email IS NULL THEN
         RETURN TRUE;
      END IF;
      v_at := INSTR(p_email, '@');
      RETURN v_at > 1 AND INSTR(p_email, '.', v_at + 1) > v_at + 1;
   END is_valid_email;

   -- -------------------------------------------
   -- is_valid_status   (R1)
   -- Purpose : TRUE for 'Active', 'Inactive', 'Suspended', 'Graduated'
   -- -------------------------------------------
   FUNCTION is_valid_status (p_status IN VARCHAR2) RETURN BOOLEAN
   IS
   BEGIN
      RETURN p_status IN (reg_constants_pkg.c_status_active, c_status_inactive,
                          c_status_suspended, c_status_graduated);
   END is_valid_status;
END trg_support_pkg;
/

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- Test of the package BEFORE any trigger exists
-- ---------------------------------------------------------------------
BEGIN
   -- raise_error with two different codes, each in its own block
   BEGIN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                  'CS202 has 25 of 25 seats taken');
   EXCEPTION
      WHEN OTHERS THEN
         DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | ' || SQLERRM);
         DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full
                                   THEN 'PASS: SQLCODE = c_err_course_full'
                                   ELSE 'FAIL' END);
   END;

   BEGIN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score, 'score 105');
   EXCEPTION
      WHEN OTHERS THEN
         DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | ' || SQLERRM);
         DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_invalid_score
                                   THEN 'PASS: SQLCODE = c_err_invalid_score'
                                   ELSE 'FAIL' END);
   END;

   -- maintenance mode flag
   DBMS_OUTPUT.PUT_LINE('Maintenance at start : '
      || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
   trg_support_pkg.set_maintenance_mode(TRUE);
   DBMS_OUTPUT.PUT_LINE('After set TRUE       : '
      || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
   trg_support_pkg.set_maintenance_mode(FALSE);
   DBMS_OUTPUT.PUT_LINE('After set FALSE      : '
      || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);

   -- Assignment 5 helpers still correct
   DBMS_OUTPUT.PUT_LINE('letter_grade(89.5) = ' || reg_util_pkg.letter_grade(89.5)
      || ', letter_grade(90) = '  || reg_util_pkg.letter_grade(90)
      || ', letter_grade(59) = '  || reg_util_pkg.letter_grade(59));
   DBMS_OUTPUT.PUT_LINE('round_score(87.3) = ' || reg_util_pkg.round_score(87.3)
      || ', round_score(91.2) = ' || reg_util_pkg.round_score(91.2)
      || ', round_score(72.75) = '|| reg_util_pkg.round_score(72.75));
END;
/
