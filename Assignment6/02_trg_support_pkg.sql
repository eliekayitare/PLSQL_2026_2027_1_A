-- ============================================================
-- Database Development with PL/SQL
-- Assignment 6 (Project): Guarding the Registrar Data - Triggers
-- Phase 1 : trg_support_pkg - error codes and maintenance mode (15 pts)
-- Script  : 02_trg_support_pkg.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- Rule R9 of Assignment 5 still holds: nothing in this package has
-- COMMIT or ROLLBACK, because the triggers call it.
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200

-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : support for all the triggers of the Registrar module:
--           the error codes, one standard way to raise an error
--           (raise_error) and the maintenance-mode switch (R10).
-- Public  : the 9 error-code constants c_err_...,
--           raise_error, set_maintenance_mode, is_maintenance_mode
-- Private : (body only) error_text, g_maintenance_mode
-- Rules   : R1, R3, R4, R5, R6, R9, R10, R11 (the error codes)
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
CREATE OR REPLACE PACKAGE trg_support_pkg IS

    -- One constant for each error of the rules table
    c_err_invalid_student CONSTANT PLS_INTEGER := -20101;   -- R1
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;  -- R3
    c_err_course_full CONSTANT PLS_INTEGER := -20103;   -- R4
    c_err_invalid_score CONSTANT PLS_INTEGER := -20104;   -- R5
    c_err_grade_change CONSTANT PLS_INTEGER := -20105;   -- R6
    c_err_course_in_use CONSTANT PLS_INTEGER := -20106;   -- R9
    c_err_capacity_too_low CONSTANT PLS_INTEGER := -20107;   -- R9
    c_err_maintenance_mode CONSTANT PLS_INTEGER := -20108;   -- R10
    c_err_gpa_too_low CONSTANT PLS_INTEGER := -20109;   -- R11

    -- Raises the error p_code with the standard text of that code,
    -- followed by ': ' and p_detail when a detail is given.
    -- Example: ORA-20103: Course is full: CS202 has 26 of 25 seats taken
    PROCEDURE raise_error (p_code   IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL);

    -- R10: the maintenance-mode switch. The flag is private in the
    -- body, so it can only be changed through set_maintenance_mode.
    PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);

    FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

    -- PRIVATE: the maintenance-mode flag (R10). It starts as FALSE in
    -- every new session and lives as long as the session.
    g_maintenance_mode BOOLEAN := FALSE;

    -- ============================================
    -- PRIVATE FUNCTION: error_text
    -- Purpose : the standard text of each error code
    -- Params  : p_code IN PLS_INTEGER
    -- Returns : the text (without the ORA- number: Oracle adds it)
    -- ============================================
FUNCTION error_text (p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
BEGIN
RETURN CASE p_code
 WHEN c_err_invalid_student    THEN 'Invalid student data'
 WHEN c_err_student_not_active THEN 'Student is not active'
 WHEN c_err_course_full        THEN 'Course is full'
 WHEN c_err_invalid_score      THEN 'Invalid score'
 WHEN c_err_grade_change       THEN 'The grade cannot be changed on its own, change the score'
 WHEN c_err_course_in_use      THEN 'Course is in use'
 WHEN c_err_capacity_too_low   THEN 'Capacity is too low'
 WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on, enrollments cannot be changed'
 WHEN c_err_gpa_too_low        THEN 'GPA is too low for this course'
ELSE 'Registrar rule violated'
END;
END error_text;

-- ============================================
-- PROCEDURE: raise_error
-- Purpose : the one place where the module raises its errors,
--           so that every message has the same format
-- Params  : p_code   IN PLS_INTEGER (one of the c_err_ constants)
--           p_detail IN VARCHAR2 DEFAULT NULL
-- Note    : RAISE_APPLICATION_ERROR accepts only -20000 to -20999;
--           any other number is replaced by -20999
-- ============================================
PROCEDURE raise_error (p_code   IN PLS_INTEGER,
p_detail IN VARCHAR2 DEFAULT NULL) IS
v_code PLS_INTEGER;
BEGIN
IF p_code BETWEEN -20999 AND -20000 THEN
v_code := p_code;
ELSE
v_code := -20999;
END IF;

RAISE_APPLICATION_ERROR(v_code, error_text(p_code)
|| CASE WHEN p_detail IS NOT NULL
THEN ': ' || p_detail
END);
END raise_error;

-- ============================================
-- PROCEDURE: set_maintenance_mode
-- Purpose : switches the maintenance mode on (TRUE) or off (FALSE)
-- Params  : p_on IN BOOLEAN
-- Rules   : R10
-- ============================================
PROCEDURE set_maintenance_mode (p_on IN BOOLEAN) IS
BEGIN
g_maintenance_mode := NVL(p_on, FALSE);
END set_maintenance_mode;

-- ============================================
-- FUNCTION: is_maintenance_mode
-- Purpose : tells whether the maintenance mode is on
-- Returns : BOOLEAN (FALSE until set_maintenance_mode(TRUE))
-- Rules   : R10
-- ============================================
FUNCTION is_maintenance_mode RETURN BOOLEAN IS
BEGIN
RETURN g_maintenance_mode;
END is_maintenance_mode;

END trg_support_pkg;
/

-- ============================================================
-- Compile check: specification and body VALID, USER_ERRORS empty
-- ============================================================
COLUMN object_name FORMAT A25
COLUMN object_type FORMAT A15
COLUMN status FORMAT A8
COLUMN name FORMAT A25
COLUMN type FORMAT A15
COLUMN text FORMAT A80

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;

SELECT name, type, line, text
FROM user_errors
WHERE name = 'TRG_SUPPORT_PKG';

-- ============================================================
-- Test of the package BEFORE any trigger is written
-- ============================================================

-- Test 1: raise_error with two different codes, each in its own
-- inner block. SQLCODE must be equal to the constant that was passed.
BEGIN
 DBMS_OUTPUT.PUT_LINE('--- Test 1: raise_error ---');

BEGIN
 trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 26 of 25 seats taken');
        DBMS_OUTPUT.PUT_LINE('FAIL | no error was raised (course full)');
EXCEPTION
WHEN OTHERS THEN
DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
IF SQLCODE = trg_support_pkg.c_err_course_full THEN
DBMS_OUTPUT.PUT_LINE('PASS | SQLCODE equals c_err_course_full');
ELSE
DBMS_OUTPUT.PUT_LINE('FAIL | SQLCODE is not c_err_course_full');
END IF;
END;

BEGIN
 trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low);   -- no detail
  DBMS_OUTPUT.PUT_LINE('FAIL | no error was raised (gpa too low)');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
    DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
     IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
     DBMS_OUTPUT.PUT_LINE('PASS | SQLCODE equals c_err_gpa_too_low');
ELSE
    DBMS_OUTPUT.PUT_LINE('FAIL | SQLCODE is not c_err_gpa_too_low');
END IF;
END;
END;
/

-- Test 2: the maintenance-mode switch (R10)
DECLARE
 FUNCTION show (p_value IN BOOLEAN) RETURN VARCHAR2 IS
  BEGIN
   RETURN CASE WHEN p_value THEN 'TRUE' ELSE 'FALSE' END;
END show;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Test 2: maintenance mode ---');
    DBMS_OUTPUT.PUT_LINE('At the start        : ' || show(trg_support_pkg.is_maintenance_mode)
                         || ' (expected FALSE)');
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After set(TRUE)     : ' || show(trg_support_pkg.is_maintenance_mode)
                         || ' (expected TRUE)');
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After set(FALSE)    : ' || show(trg_support_pkg.is_maintenance_mode)
                         || ' (expected FALSE)');
END;
/

-- Test 3: the Assignment 5 functions that the triggers will reuse
-- still return the right values
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Test 3: reg_util_pkg from Assignment 5 ---');
    DBMS_OUTPUT.PUT_LINE('letter_grade(95)   = ' || reg_util_pkg.letter_grade(95)   || ' (expected A)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(89.5) = ' || reg_util_pkg.letter_grade(89.5) || ' (expected B)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(70)   = ' || reg_util_pkg.letter_grade(70)   || ' (expected C)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(60)   = ' || reg_util_pkg.letter_grade(60)   || ' (expected D)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(59.5) = ' || reg_util_pkg.letter_grade(59.5) || ' (expected F)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(NULL) = ' || NVL(reg_util_pkg.letter_grade(NULL), 'NULL') || ' (expected NULL)');
    DBMS_OUTPUT.PUT_LINE('round_score(87.3)  = ' || RTRIM(TO_CHAR(reg_util_pkg.round_score(87.3), 'FM990.99',
                         'NLS_NUMERIC_CHARACTERS=''.,'''), '.') || ' (expected 87.5)');
    DBMS_OUTPUT.PUT_LINE('round_score(91.2)  = ' || RTRIM(TO_CHAR(reg_util_pkg.round_score(91.2), 'FM990.99',
                         'NLS_NUMERIC_CHARACTERS=''.,'''), '.') || ' (expected 91)');
    DBMS_OUTPUT.PUT_LINE('round_score(59.7)  = ' || RTRIM(TO_CHAR(reg_util_pkg.round_score(59.7), 'FM990.99',
                         'NLS_NUMERIC_CHARACTERS=''.,'''), '.') || ' (expected 59.5)');
END;
/
