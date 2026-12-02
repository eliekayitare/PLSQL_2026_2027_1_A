-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared support for the triggers: error codes, one error
--           format, and the maintenance-mode switch (R10)
-- Public  : c_err_* constants, raise_error, set_maintenance_mode,
--           is_maintenance_mode
-- Private : error_text (standard text per code), g_maintenance flag
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
CREATE OR REPLACE PACKAGE trg_support_pkg IS

  c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;
  c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
  c_err_course_full         CONSTANT PLS_INTEGER := -20103;
  c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
  c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
  c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
  c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
  c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
  c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL);

  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);

  FUNCTION  is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

  -- R10 flag: private, so it can only be changed through set_maintenance_mode
  g_maintenance BOOLEAN := FALSE;

  -- -----------------------------------------------------------------
  -- error_text (PRIVATE): the standard text for each error code
  -- -----------------------------------------------------------------
  FUNCTION error_text (p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_code
             WHEN c_err_invalid_student    THEN 'Invalid student data'
             WHEN c_err_student_not_active THEN 'Student is not active'
             WHEN c_err_course_full        THEN 'Course is full'
             WHEN c_err_invalid_score      THEN 'Invalid score'
             WHEN c_err_grade_change       THEN 'Grade cannot be changed on its own'
             WHEN c_err_course_in_use      THEN 'Course is in use'
             WHEN c_err_capacity_too_low   THEN 'Capacity too low'
             WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on'
             WHEN c_err_gpa_too_low        THEN 'GPA too low'
             ELSE 'Unexpected error'
           END;
  END error_text;

  -- -----------------------------------------------------------------
  -- raise_error: RAISE_APPLICATION_ERROR with the standard text plus the
  -- detail. Oracle adds the 'ORA-20103: ' prefix when the error is shown.
  -- -----------------------------------------------------------------
  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    RAISE_APPLICATION_ERROR(p_code,
        error_text(p_code) || CASE WHEN p_detail IS NOT NULL
                                   THEN ': ' || p_detail END);
  END raise_error;

  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN) IS
  BEGIN
    g_maintenance := NVL(p_on, FALSE);
  END set_maintenance_mode;

  FUNCTION is_maintenance_mode RETURN BOOLEAN IS
  BEGIN
    RETURN g_maintenance;
  END is_maintenance_mode;

END trg_support_pkg;
/

SHOW ERRORS PACKAGE trg_support_pkg
SHOW ERRORS PACKAGE BODY trg_support_pkg

-- ---------------------------------------------------------------------
-- Test: two different codes, each in its own inner block
-- ---------------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED
BEGIN
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 25 of 25 seats taken');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full
                                THEN 'PASS' ELSE 'FAIL' END);
  END;

  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low);
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_gpa_too_low
                                THEN 'PASS' ELSE 'FAIL' END);
  END;
END;
/

-- Maintenance mode: starts FALSE, can be switched on and off
BEGIN
  DBMS_OUTPUT.PUT_LINE('Initial: ' ||
      CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(TRUE);
  DBMS_OUTPUT.PUT_LINE('After set(TRUE): ' ||
      CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(FALSE);
  DBMS_OUTPUT.PUT_LINE('After set(FALSE): ' ||
      CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
END;
/

-- Assignment 5 helpers still work
SELECT reg_util_pkg.letter_grade(95)   AS grade_95,
       reg_util_pkg.letter_grade(59.5) AS grade_595,
       reg_util_pkg.letter_grade(NULL) AS grade_null,
       reg_util_pkg.round_score(87.3)  AS round_873,
       reg_util_pkg.round_score(72.74) AS round_7274
FROM   dual;