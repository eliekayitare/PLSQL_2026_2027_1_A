-- =========================================================
-- Assignment 6: Guarding the Registrar Data
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- Group: A
-- File: 02_trg_support_pkg.sql
-- =========================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Assignment 6 validation error codes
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

    PROCEDURE set_maintenance_mode(
        p_enabled IN BOOLEAN
    );

    FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private package state
    g_maintenance_mode BOOLEAN := FALSE;

    -- Private function: builds the standard message for each error code
    FUNCTION build_error_message(
        p_code IN PLS_INTEGER
    ) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student data.';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active.';
            WHEN c_err_course_full THEN
                RETURN 'Course capacity exceeded.';
            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score.';
            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed independently.';
            WHEN c_err_course_in_use THEN
                RETURN 'Course has existing enrollments.';
            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity is below active enrollment.';
            WHEN c_err_maintenance_mode THEN
                RETURN 'Enrollment changes are blocked during maintenance.';
            WHEN c_err_gpa_too_low THEN
                RETURN 'Student GPA is below the required minimum.';
            ELSE
                RETURN 'Registrar validation error.';
        END CASE;
    END build_error_message;


    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_message VARCHAR2(4000);
    BEGIN
        v_message := build_error_message(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ' ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(p_code, v_message);
    END raise_error;


    PROCEDURE set_maintenance_mode(
        p_enabled IN BOOLEAN
    ) IS
    BEGIN
        g_maintenance_mode := p_enabled;
    END set_maintenance_mode;


    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/
