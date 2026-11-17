-- =====================================================================
-- Assignment 6 - Script 02 : trg_support_pkg (Phase 1)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200

-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared logic for the triggers: one error code per rule,
--           a single raise_error with a standard message format,
--           maintenance mode (R10), and the status / e-mail checks
--           of rule R1 so the triggers stay short
-- Public  : c_err_invalid_student, c_err_student_not_active,
--           c_err_course_full, c_err_invalid_score, c_err_grade_change,
--           c_err_course_in_use, c_err_capacity_too_low,
--           c_err_maintenance_mode, c_err_gpa_too_low,
--           c_status_inactive, c_status_suspended, c_status_graduated,
--           c_enr_dropped, c_audit_insert, c_audit_update,
--           c_audit_delete,
--           raise_error, set_maintenance_mode, is_maintenance_mode,
--           valid_student_status, valid_email
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- ===========================================
CREATE OR REPLACE PACKAGE trg_support_pkg IS

    -- error codes, one per rule in the rules table
    c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;  -- R1
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;  -- R3
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;  -- R4
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;  -- R5
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;  -- R6
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;  -- R9
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;  -- R9
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;  -- R10
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;  -- R11

    -- status values the triggers need besides 'Active'
    -- ('Active' itself comes from reg_constants_pkg)
    c_status_inactive   CONSTANT VARCHAR2(20) := 'Inactive';
    c_status_suspended  CONSTANT VARCHAR2(20) := 'Suspended';
    c_status_graduated  CONSTANT VARCHAR2(20) := 'Graduated';
    c_enr_dropped       CONSTANT VARCHAR2(20) := 'Dropped';      -- R8

    -- audit action codes (R7)
    c_audit_insert      CONSTANT CHAR(1) := 'I';
    c_audit_update      CONSTANT CHAR(1) := 'U';
    c_audit_delete      CONSTANT CHAR(1) := 'D';

    -- raises p_code with the standard text for that code + the detail
    PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                           p_detail IN VARCHAR2 DEFAULT NULL);

    -- R10
    PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);
    FUNCTION  is_maintenance_mode RETURN BOOLEAN;

    -- R1 helpers
    FUNCTION valid_student_status (p_status IN VARCHAR2) RETURN BOOLEAN;
    FUNCTION valid_email          (p_email  IN VARCHAR2) RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

    -- private flag: can only be changed through set_maintenance_mode
    g_maintenance BOOLEAN := FALSE;

    -- ===========================================
    -- FUNCTION: error_text (PRIVATE)
    -- Purpose : the standard message for each error code
    -- Params  : p_code IN PLS_INTEGER
    -- Returns : the text that starts every trigger error message
    -- Rules   : all (one text per error in the rules table)
    -- ===========================================
    FUNCTION error_text (p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN c_err_invalid_student    THEN 'Invalid student data'
                   WHEN c_err_student_not_active THEN 'Student is not active'
                   WHEN c_err_course_full        THEN 'Course is full'
                   WHEN c_err_invalid_score      THEN 'Invalid score'
                   WHEN c_err_grade_change       THEN 'A grade can only change through its score'
                   WHEN c_err_course_in_use      THEN 'Course still has enrollments'
                   WHEN c_err_capacity_too_low   THEN 'Capacity below current Active enrollments'
                   WHEN c_err_maintenance_mode   THEN 'Enrollments are locked: maintenance mode'
                   WHEN c_err_gpa_too_low        THEN 'GPA too low for a 500-level course'
                   ELSE 'Registrar rule violated'
               END;
    END error_text;

    -- ===========================================
    -- PROCEDURE: raise_error
    -- Purpose : raises an application error with the standard message
    --           followed by the detail, e.g.
    --           ORA-20103: Course is full: CS202 has 25 of 25 seats taken
    -- Params  : p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL
    -- Rules   : all error rules (single place that raises them)
    -- ===========================================
    PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                           p_detail IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        RAISE_APPLICATION_ERROR(
            p_code,
            error_text(p_code)
            || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END);
    END raise_error;

    -- ===========================================
    -- PROCEDURE: set_maintenance_mode
    -- Purpose : switches maintenance mode on or off (NULL = off)
    -- Params  : p_on IN BOOLEAN
    -- Rules   : R10
    -- ===========================================
    PROCEDURE set_maintenance_mode (p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance := NVL(p_on, FALSE);
    END set_maintenance_mode;

    -- ===========================================
    -- FUNCTION: is_maintenance_mode
    -- Purpose : tells the triggers whether maintenance mode is on
    -- Params  : none
    -- Returns : TRUE / FALSE
    -- Rules   : R10
    -- ===========================================
    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance;
    END is_maintenance_mode;

    -- ===========================================
    -- FUNCTION: valid_student_status
    -- Purpose : checks a student status against the four allowed values
    -- Params  : p_status IN VARCHAR2
    -- Returns : TRUE if allowed
    -- Rules   : R1
    -- ===========================================
    FUNCTION valid_student_status (p_status IN VARCHAR2) RETURN BOOLEAN IS
    BEGIN
        RETURN p_status IN (reg_constants_pkg.c_student_active,
                            c_status_inactive,
                            c_status_suspended,
                            c_status_graduated);
    END valid_student_status;

    -- ===========================================
    -- FUNCTION: valid_email
    -- Purpose : an e-mail must contain '@' and a '.' somewhere after it
    -- Params  : p_email IN VARCHAR2
    -- Returns : TRUE if the format is acceptable
    -- Rules   : R1
    -- ===========================================
    FUNCTION valid_email (p_email IN VARCHAR2) RETURN BOOLEAN IS
        v_at PLS_INTEGER := INSTR(p_email, '@');
    BEGIN
        RETURN v_at > 0 AND INSTR(p_email, '.', v_at + 1) > 0;
    END valid_email;

END trg_support_pkg;
/

-- ---------------------------------------------------------------------
-- Compilation check
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- Test before any trigger exists: raise_error with two codes, each in
-- its own inner block, SQLCODE compared with the constant passed in.
-- Also maintenance mode and the Assignment 5 functions.
-- ---------------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- raise_error, code 1 ---');
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE : ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM : ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS: SQLCODE equals c_err_course_full');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL');
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('--- raise_error, code 2 ---');
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                    'score 105 is outside 0-100');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE : ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM : ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('PASS: SQLCODE equals c_err_invalid_score');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL');
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('--- maintenance mode ---');
    DBMS_OUTPUT.PUT_LINE('Default      : ' || CASE WHEN trg_support_pkg.is_maintenance_mode
                                                   THEN 'ON' ELSE 'OFF' END);
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After TRUE   : ' || CASE WHEN trg_support_pkg.is_maintenance_mode
                                                   THEN 'ON' ELSE 'OFF' END);
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After FALSE  : ' || CASE WHEN trg_support_pkg.is_maintenance_mode
                                                   THEN 'ON' ELSE 'OFF' END);

    DBMS_OUTPUT.PUT_LINE('--- Assignment 5 functions still work ---');
    DBMS_OUTPUT.PUT_LINE('round_score(87.3)  = ' || reg_util_pkg.round_score(87.3));
    DBMS_OUTPUT.PUT_LINE('round_score(64.75) = ' || reg_util_pkg.round_score(64.75));
    DBMS_OUTPUT.PUT_LINE('letter_grade(87.5) = ' || reg_util_pkg.letter_grade(87.5));
    DBMS_OUTPUT.PUT_LINE('letter_grade(59.5) = ' || reg_util_pkg.letter_grade(59.5));
    DBMS_OUTPUT.PUT_LINE('letter_grade(NULL) = ' || NVL(reg_util_pkg.letter_grade(NULL), 'NULL'));
END;
/
