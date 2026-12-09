-- ===========================================
-- package : trg_support_pkg
-- purpose : centralised error codes and maintenance mode flag for triggers
-- rules   : r10–r11
-- public  : raise_error, set_maintenance_mode, is_maintenance_mode
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- Package specification
CREATE OR REPLACE PACKAGE trg_support_pkg AS
    -- Error codes (-20xxx range reserved for application errors in Oracle)
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL);

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION  is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

-- Package body
CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    g_maintenance BOOLEAN := FALSE;

    FUNCTION error_text(p IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p
            WHEN c_err_invalid_student    THEN RETURN 'Invalid student data';
            WHEN c_err_student_not_active THEN RETURN 'Student is not Active';
            WHEN c_err_course_full        THEN RETURN 'Course is full';
            WHEN c_err_invalid_score      THEN RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change       THEN RETURN 'Grade cannot be changed without updating score';
            WHEN c_err_course_in_use      THEN RETURN 'Course has existing enrollments';
            WHEN c_err_capacity_too_low   THEN RETURN 'New capacity is below current active enrollment count';
            WHEN c_err_maintenance_mode   THEN RETURN 'Registrar system is in maintenance mode';
            WHEN c_err_gpa_too_low        THEN RETURN 'GPA below 500-level requirement (3.0)';
            ELSE RETURN 'Unknown registrar error';
        END CASE;
    END error_text;

    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        RAISE_APPLICATION_ERROR(
            p_code,
            error_text(p_code) || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END
        );
    END raise_error;

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance := p_on;
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- Smoke test: verify error messages print correctly
SET SERVEROUTPUT ON;
BEGIN
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'test');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
    END;

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'CS501');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
    END;
END;
/
