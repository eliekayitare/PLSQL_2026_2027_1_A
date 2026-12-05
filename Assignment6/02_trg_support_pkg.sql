SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared logic of the triggers: error codes, one error format, maintenance mode
-- Public  : c_err_invalid_student, c_err_student_not_active, c_err_course_full,
--           c_err_invalid_score, c_err_grade_change, c_err_course_in_use,
--           c_err_capacity_too_low, c_err_maintenance_mode, c_err_gpa_too_low,
--           raise_error, set_maintenance_mode, is_maintenance_mode
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- Every trigger raises its errors through raise_error, so the numbers are typed in one
-- place only. The maintenance flag is not in the specification: it lives in the body, and
-- only set_maintenance_mode can change it.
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

    FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

    -- private flag for rule R10, FALSE at the start of every session
    g_maintenance_mode BOOLEAN := FALSE;

    -- -------------------------------------------
    -- error_text (private)
    -- Purpose : the standard text of each error code
    -- Params  : p_code IN PLS_INTEGER
    -- Rules   : R1 to R11 (messages only)
    -- -------------------------------------------
    FUNCTION error_text (p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN c_err_invalid_student    THEN 'Invalid student data'
                   WHEN c_err_student_not_active THEN 'Student is not active'
                   WHEN c_err_course_full        THEN 'Course is full'
                   WHEN c_err_invalid_score      THEN 'Invalid score'
                   WHEN c_err_grade_change       THEN 'Grade cannot be changed directly'
                   WHEN c_err_course_in_use      THEN 'Course is still in use'
                   WHEN c_err_capacity_too_low   THEN 'Capacity is below the current enrollments'
                   WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on'
                   WHEN c_err_gpa_too_low        THEN 'GPA is too low for this course level'
                   ELSE 'Unknown error'
               END;
    END error_text;

    -- -------------------------------------------
    -- raise_error
    -- Purpose : raises an application error with the standard text plus a detail
    -- Params  : p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL
    -- Rules   : all error rules (-20101 to -20109)
    -- -------------------------------------------
    PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                           p_detail IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        RAISE_APPLICATION_ERROR(p_code,
            error_text(p_code) || CASE WHEN p_detail IS NULL THEN NULL ELSE ': ' || p_detail END);
    END raise_error;

    -- -------------------------------------------
    -- set_maintenance_mode
    -- Purpose : switches maintenance mode on or off (a NULL counts as off)
    -- Params  : p_on IN BOOLEAN
    -- Rules   : R10
    -- -------------------------------------------
    PROCEDURE set_maintenance_mode (p_on IN BOOLEAN) IS
    BEGIN
        IF p_on IS NULL THEN
            g_maintenance_mode := FALSE;
        ELSE
            g_maintenance_mode := p_on;
        END IF;
    END set_maintenance_mode;

    -- -------------------------------------------
    -- is_maintenance_mode
    -- Purpose : tells whether maintenance mode is on
    -- Returns : BOOLEAN
    -- Rules   : R10
    -- -------------------------------------------
    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- ===========================================
-- PHASE 1 TEST: trg_support_pkg and the Assignment 5 functions, before any trigger exists
-- ===========================================
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- raise_error with two different codes ---');

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS - the code matches c_err_course_full');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL - unexpected code');
            END IF;
    END;

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    'CS501 needs a GPA of at least 3.0');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS - the code matches c_err_gpa_too_low');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL - unexpected code');
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('--- maintenance mode ---');
    DBMS_OUTPUT.PUT_LINE('At the start : ' || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After TRUE   : ' || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After FALSE  : ' || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);

    DBMS_OUTPUT.PUT_LINE('--- Assignment 5 functions ---');
    DBMS_OUTPUT.PUT_LINE('letter_grade(95) = ' || reg_util_pkg.letter_grade(95) || '   (expected A)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(87.5) = ' || reg_util_pkg.letter_grade(87.5) || '   (expected B)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(72) = ' || reg_util_pkg.letter_grade(72) || '   (expected C)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(61) = ' || reg_util_pkg.letter_grade(61) || '   (expected D)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(40) = ' || reg_util_pkg.letter_grade(40) || '   (expected F)');
    DBMS_OUTPUT.PUT_LINE('round_score(87.3) = ' || reg_util_pkg.round_score(87.3) || '   (expected 87.5)');
    DBMS_OUTPUT.PUT_LINE('round_score(91.2) = ' || reg_util_pkg.round_score(91.2) || '   (expected 91)');
    DBMS_OUTPUT.PUT_LINE('round_score(72.8) = ' || reg_util_pkg.round_score(72.8) || '   (expected 73)');
END;
/
