 File: 02_trg_support_pkg.sql
-- PACKAGE: trg_support_pkg
-- Purpose: Central error codes, error raising, and maintenance mode flag (R1-R11)
-- Public : c_err_* constants, raise_error, set_maintenance_mode, is_maintenance_mode
-- Author : MUREKATETE Joyce
-- ============================================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS
    c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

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

    -- Purpose: Return standard error text for each application error code
    FUNCTION error_message(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student data or status';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not Active';
            WHEN c_err_course_full THEN
                RETURN 'Course is full';
            WHEN c_err_invalid_score THEN
                RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed directly without changing score';
            WHEN c_err_course_in_use THEN
                RETURN 'Course has existing enrollments and cannot be deleted';
            WHEN c_err_capacity_too_low THEN
                RETURN 'New capacity is lower than active enrollments';
            WHEN c_err_maintenance_mode THEN
                RETURN 'Registrar is in maintenance mode; enrollment changes blocked';
            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA is below 3.0 required for 500-level course';
            ELSE
                RETURN 'Registrar rule violation';
        END CASE;
    END error_message;

    -- Purpose: Raise application error using standard message + optional detail
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_msg VARCHAR2(500);
    BEGIN
        v_msg := error_message(p_code);
        IF p_detail IS NOT NULL AND TRIM(p_detail) IS NOT NULL THEN
            v_msg := v_msg || ': ' || TRIM(p_detail);
        END IF;
        RAISE_APPLICATION_ERROR(p_code, SUBSTR(v_msg, 1, 500));
    END raise_error;

    -- Purpose: Toggle maintenance mode flag (R10)
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance_mode := NVL(p_on, FALSE);
    END set_maintenance_mode;

    -- Purpose: Check whether maintenance mode is active (R10)
    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- Quick test of trg_support_pkg and Assignment 5 utility functions
SET SERVEROUTPUT ON 
DECLARE
BEGIN
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score, 'Test 105');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Caught 1 -> SQLCODE=' || SQLCODE || ', SQLERRM=' || SQLERRM);
    END;

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'Test GPA 2.4');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Caught 2 -> SQLCODE=' || SQLCODE || ', SQLERRM=' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE('round_score(87.3)=' || reg_util_pkg.round_score(87.3));
    DBMS_OUTPUT.PUT_LINE('letter_grade(87.5)=' || reg_util_pkg.letter_grade(87.5));
END;
/

