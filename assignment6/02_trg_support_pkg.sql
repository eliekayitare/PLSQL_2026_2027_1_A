-- ===========================================
-- PACKAGE: trg_support_pkg (Assignment 6, Phase 1)
-- Purpose: error codes and messages shared by all triggers, and the
--          maintenance-mode flag for rule R10
-- Author : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE trg_support_pkg AS

  c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
  c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
  c_err_course_full        CONSTANT PLS_INTEGER := -20103;
  c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
  c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
  c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
  c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
  c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
  c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

  -- Raises the error with the standard text of the code, followed by the detail
  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL);

  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);

  FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

  -- Only set_maintenance_mode can change it
  v_maintenance BOOLEAN := FALSE;

  FUNCTION error_text (p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_code
             WHEN c_err_invalid_student    THEN 'Invalid student data'
             WHEN c_err_student_not_active THEN 'Student is not active'
             WHEN c_err_course_full        THEN 'Course is full'
             WHEN c_err_invalid_score      THEN 'Invalid score'
             WHEN c_err_grade_change       THEN 'Grade cannot be changed on its own'
             WHEN c_err_course_in_use      THEN 'Course is in use'
             WHEN c_err_capacity_too_low   THEN 'Capacity is too low'
             WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on'
             WHEN c_err_gpa_too_low        THEN 'GPA is too low'
             ELSE 'Unexpected error'
           END;
  END error_text;

  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    RAISE_APPLICATION_ERROR(p_code,
        error_text(p_code) || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END);
  END raise_error;

  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN) IS
  BEGIN
    v_maintenance := NVL(p_on, FALSE);
  END set_maintenance_mode;

  FUNCTION is_maintenance_mode RETURN BOOLEAN IS
  BEGIN
    RETURN v_maintenance;
  END is_maintenance_mode;

END trg_support_pkg;
/

SHOW ERRORS PACKAGE trg_support_pkg
SHOW ERRORS PACKAGE BODY trg_support_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;

-- ---------- Test: error codes, maintenance mode and the Assignment 5 helpers ----------
PROMPT === Error codes ===
BEGIN
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 25 of 25 seats taken');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Test 1: SQLCODE ' || SQLCODE || ' - '
        || CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full THEN 'PASS' ELSE 'FAIL' END);
      DBMS_OUTPUT.PUT_LINE(SQLERRM);
  END;

  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score);
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Test 2: SQLCODE ' || SQLCODE || ' - '
        || CASE WHEN SQLCODE = trg_support_pkg.c_err_invalid_score THEN 'PASS' ELSE 'FAIL' END);
      DBMS_OUTPUT.PUT_LINE(SQLERRM);
  END;
END;
/

PROMPT === Maintenance mode ===
BEGIN
  DBMS_OUTPUT.PUT_LINE('At the start : '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(TRUE);
  DBMS_OUTPUT.PUT_LINE('After TRUE    : '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(FALSE);
  DBMS_OUTPUT.PUT_LINE('After FALSE   : '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
END;
/

PROMPT === reg_util_pkg from Assignment 5 ===
SELECT reg_util_pkg.letter_grade(95)   AS g95,
       reg_util_pkg.letter_grade(85)   AS g85,
       reg_util_pkg.letter_grade(75)   AS g75,
       reg_util_pkg.letter_grade(65)   AS g65,
       reg_util_pkg.letter_grade(55)   AS g55,
       reg_util_pkg.round_score(87.3)  AS r_87_3,
       reg_util_pkg.round_score(87.2)  AS r_87_2
FROM   dual;