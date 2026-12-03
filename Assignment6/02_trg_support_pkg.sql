-- =========================================================
-- PACKAGE: TRG_SUPPORT_PKG
-- Purpose: Support validation triggers in Assignment 6
-- =========================================================


-- =========================================================
-- 1. PACKAGE SPECIFICATION
-- Public constants and procedures/functions
-- Author  : Gisele Dushimimana | ID: 26710
-- =========================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Error codes
    c_err_invalid_student CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low CONSTANT PLS_INTEGER := -20109;

    -- Public procedure to raise application errors
    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Enable or disable maintenance mode
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    -- Check maintenance mode status
    FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

-- =========================================================
-- 2. PACKAGE BODY
-- Private variable, private function and implementations
-- =========================================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private maintenance mode variable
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
                RETURN 'Student is not Active';

            WHEN c_err_course_full THEN
                RETURN 'Course is full';

            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score';

            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed without changing score';

            WHEN c_err_course_in_use THEN
                RETURN 'Course cannot be deleted because it has enrollments';

            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity is below current Active enrollments';

            WHEN c_err_maintenance_mode THEN
                RETURN 'Registrar is in maintenance mode';

            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA must be at least 3.0 for 500-level courses';

            ELSE
                RETURN 'Unknown application error';
        END CASE;
    END get_error_message;


    -- Public procedure: raise application error
    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_message VARCHAR2(4000);
    BEGIN
        v_message := get_error_message(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(p_code, v_message);
    END raise_error;


    -- Public procedure: set maintenance mode
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN)
    IS
    BEGIN
        g_maintenance_mode := p_on;
    END set_maintenance_mode;


    -- Public function: check maintenance mode
    FUNCTION is_maintenance_mode RETURN BOOLEAN
    IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

Test:


SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE('===== PHASE 1 PACKAGE TEST =====');

    -- Test 1: Invalid student error
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Test student'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid student error');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                RAISE;
            END IF;
    END;

    -- Test 2: Course full error
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Course full error');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                RAISE;
            END IF;
    END;

    -- Test 3: Turn maintenance mode ON
    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode() THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Maintenance mode ON');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Maintenance mode ON');
    END IF;

    -- Test 4: Turn maintenance mode OFF
    trg_support_pkg.set_maintenance_mode(FALSE);

    IF NOT trg_support_pkg.is_maintenance_mode() THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Maintenance mode OFF');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Maintenance mode OFF');
    END IF;

    DBMS_OUTPUT.PUT_LINE('===== TEST COMPLETED =====');
END;
/