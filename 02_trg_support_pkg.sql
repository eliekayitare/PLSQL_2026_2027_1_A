-- ===========================================
-- Package : trg_support_pkg
-- Purpose : Trigger support and error code maintenance
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ================================

CREATE OR REPLACE PACKAGE trg_support_pkg IS

    -- Error-code constants
    c_err_invalid_student       CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active    CONSTANT PLS_INTEGER := -20102;
    c_err_course_full           CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score         CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change          CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use         CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low      CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode      CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low           CONSTANT PLS_INTEGER := -20109;

    -- Centralised error handling
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Maintenance mode control
    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    );

    FUNCTION is_maintenance_mode
        RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

    -- Private maintenance flag
    g_maintenance_mode BOOLEAN := FALSE;


    -- Private function: returns standard error messages
    FUNCTION get_error_message(
        p_code IN PLS_INTEGER
    ) RETURN VARCHAR2
    IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student';

            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active';

            WHEN c_err_course_full THEN
                RETURN 'Course is full';

            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score';

            WHEN c_err_grade_change THEN
                RETURN 'Grade change is not allowed';

            WHEN c_err_course_in_use THEN
                RETURN 'Course is in use';

            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity is too low';

            WHEN c_err_maintenance_mode THEN
                RETURN 'System is in maintenance mode';

            WHEN c_err_gpa_too_low THEN
                RETURN 'Student GPA is too low';

            ELSE
                RETURN 'Unknown application error';
        END CASE;
    END get_error_message;


    -- Centralised error handling
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_message VARCHAR2(2000);
    BEGIN
        v_message := get_error_message(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(p_code, v_message);
    END raise_error;


    -- Enable or disable maintenance mode
    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    )
    IS
    BEGIN
        g_maintenance_mode := p_on;
    END set_maintenance_mode;


    -- Check maintenance mode
    FUNCTION is_maintenance_mode
        RETURN BOOLEAN
    IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/