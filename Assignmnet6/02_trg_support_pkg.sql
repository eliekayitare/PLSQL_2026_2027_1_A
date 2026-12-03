--------------------------------------------------------------------------------
-- PACKAGE: trg_support_pkg
-- Purpose: Error-code constants (-20101..-20109), standardized error raising,
--          and session-level maintenance mode flag (R1-R11)
-- Public   : c_err_* constants, raise_error, set_maintenance_mode,is_maintenance_mode
-- Author   : Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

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

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS
    g_maintenance_mode BOOLEAN := FALSE;

    -- Private helper: returns standard error message text for each error code
    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student data';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active';
            WHEN c_err_course_full THEN
                RETURN 'Course is full';
            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score value (must be between 0 and 100)';
            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed directly without changing score';
            WHEN c_err_course_in_use THEN
                RETURN 'Course cannot be deleted while enrollments exist';
            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity cannot be lower than active enrollments';
            WHEN c_err_maintenance_mode THEN
                RETURN 'Enrollments are locked due to maintenance mode';
            WHEN c_err_gpa_too_low THEN
                RETURN 'Student GPA is below required minimum for 500-level course';
            ELSE
                RETURN 'Registrar rule violation';
        END CASE;
    END error_text;

    -- Purpose: Raise application error with standard message and optional detail
    -- Params : p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL
    -- Rules  : R1-R11
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_msg VARCHAR2(500);
    BEGIN
        v_msg := error_text(p_code);
        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;
        RAISE_APPLICATION_ERROR(p_code, v_msg);
    END raise_error;

    -- Purpose: Toggle private maintenance mode flag for rule R10
    -- Params : p_on IN BOOLEAN
    -- Rules  : R10
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance_mode := NVL(p_on, FALSE);
    END set_maintenance_mode;

    -- Purpose: Return current maintenance mode state
    -- Params : None
    -- Rules  : R10
    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;
END trg_support_pkg;
/

-- Phase 1 verification block: test error codes and Assignment 5 helper functions
SET SERVEROUTPUT ON;
DECLARE
    v_test_val VARCHAR2(50);
    v_rnd_val  NUMBER;
BEGIN
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 at capacity');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 1 SQLCODE: ' || SQLCODE || ' | SQLERRM: ' || SQLERRM);
    END;

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'GPA 2.40 < 3.00');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 2 SQLCODE: ' || SQLCODE || ' | SQLERRM: ' || SQLERRM);
    END;

    v_rnd_val  := reg_util_pkg.round_score(87.3);
    v_test_val := reg_util_pkg.letter_grade(v_rnd_val);
    DBMS_OUTPUT.PUT_LINE('Assignment 5 check -> rounded: ' || v_rnd_val || ', grade: ' || v_test_val);
END;
/