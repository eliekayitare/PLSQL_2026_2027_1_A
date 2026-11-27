-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : Error codes, raise_error procedure
--           and maintenance mode flag for all
--           triggers in Assignment 6
-- Public  : error code constants,
--           raise_error, set_maintenance_mode,
--           is_maintenance_mode
-- Author  : Melissa | ID: 28478
-- ===========================================

SET SERVEROUTPUT ON


-- ── Specification ───────────────────────────────
CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- ── Error code constants ─────────────────────
    -- Every trigger calls raise_error with one of
    -- these constants - no trigger types a literal
    -- error number directly (e.g. -20103).
    c_err_invalid_student   CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

    -- Raises RAISE_APPLICATION_ERROR with a
    -- standard message built from the error code
    -- plus an optional detail string
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Turns maintenance mode on (TRUE) or off (FALSE)
    -- When TRUE, trg_enrollments_maintenance blocks
    -- all DML on ENROLLMENTS
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    -- Returns the current maintenance mode flag
    FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/


-- ── Body ────────────────────────────────────────
CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private flag - only changeable via set_maintenance_mode
    v_maintenance_mode BOOLEAN := FALSE;


    -- -------------------------------------------
    -- PRIVATE FUNCTION: error_text
    -- Purpose : returns the standard message for
    --           each error code
    -- -------------------------------------------
    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN -20101 THEN RETURN 'Invalid student or student data';
            WHEN -20102 THEN RETURN 'Student is not active';
            WHEN -20103 THEN RETURN 'Course is full';
            WHEN -20104 THEN RETURN 'Score is out of valid range (0-100)';
            WHEN -20105 THEN RETURN 'Grade cannot be changed without changing the score';
            WHEN -20106 THEN RETURN 'Course has enrollments and cannot be deleted';
            WHEN -20107 THEN RETURN 'New capacity is below current active enrollment count';
            WHEN -20108 THEN RETURN 'System is in maintenance mode - no changes allowed';
            WHEN -20109 THEN RETURN 'GPA too low for a 500-level course (minimum 3.0 required)';
            ELSE             RETURN 'Unknown error';
        END CASE;
    END;


    -- -------------------------------------------
    -- PUBLIC PROCEDURE: raise_error
    -- Purpose : builds a formatted message and
    --           calls RAISE_APPLICATION_ERROR
    -- Params  : p_code IN PLS_INTEGER
    --           p_detail IN VARCHAR2 DEFAULT NULL
    -- -------------------------------------------
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) AS
        v_msg VARCHAR2(500);
    BEGIN
        v_msg := 'ORA' || p_code || ': '
               || error_text(p_code);
        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;
        RAISE_APPLICATION_ERROR(p_code, v_msg);
    END;


    -- -------------------------------------------
    -- PUBLIC PROCEDURE: set_maintenance_mode
    -- Purpose : turns maintenance mode on or off
    -- Params  : p_on IN BOOLEAN
    -- -------------------------------------------
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) AS
    BEGIN
        v_maintenance_mode := p_on;
        IF p_on THEN
            DBMS_OUTPUT.PUT_LINE('Maintenance mode: ON');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Maintenance mode: OFF');
        END IF;
    END;


    -- -------------------------------------------
    -- PUBLIC FUNCTION: is_maintenance_mode
    -- Purpose : returns the maintenance mode flag
    -- Returns : BOOLEAN
    -- -------------------------------------------
    FUNCTION is_maintenance_mode RETURN BOOLEAN AS
    BEGIN
        RETURN v_maintenance_mode;
    END;

END trg_support_pkg;
/


-- ── Confirm valid ────────────────────────────────
PROMPT === trg_support_pkg status ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'TRG_SUPPORT_PKG'
 ORDER BY object_type;


-- ── Test: call raise_error with two codes ────────
PROMPT === Test raise_error (-20104 invalid score) ===
BEGIN
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score,
            'score 105 is above the maximum');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('PASS | SQLCODE: ' || SQLCODE);
                DBMS_OUTPUT.PUT_LINE('      ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL | unexpected SQLCODE: ' || SQLCODE);
            END IF;
    END;
END;
/

PROMPT === Test raise_error (-20103 course full) ===
BEGIN
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS | SQLCODE: ' || SQLCODE);
                DBMS_OUTPUT.PUT_LINE('      ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL | unexpected SQLCODE: ' || SQLCODE);
            END IF;
    END;
END;
/


-- ── Test: reg_util_pkg functions still work ──────
PROMPT === reg_util_pkg.letter_grade still correct ===
SELECT reg_util_pkg.letter_grade(92)  AS a_grade,
       reg_util_pkg.letter_grade(78)  AS c_grade,
       reg_util_pkg.letter_grade(55)  AS f_grade
FROM dual;

PROMPT === reg_util_pkg.round_score still correct ===
SELECT reg_util_pkg.round_score(87.3) AS rounded_87_3,
       reg_util_pkg.round_score(91.2) AS rounded_91_2
FROM dual;


-- ── Test: maintenance mode ───────────────────────
PROMPT === Maintenance mode test ===
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: mode is ON');
    END IF;
    trg_support_pkg.set_maintenance_mode(FALSE);
    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: mode is OFF');
    END IF;
END;
/
