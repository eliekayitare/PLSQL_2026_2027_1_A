-- =========================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- File: 02_trg_support_pkg.sql
-- Purpose: Centralized trigger error handling and maintenance mode
-- Student: Alaa Faheem Saeed Balhusn
-- Student ID: 28530
-- =========================================================

--Package trg_support_pkg Specification
CREATE OR REPLACE PACKAGE trg_support_pkg AS

    c_err_invalid_student   CONSTANT PLS_INTEGER := -20101;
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

--Package trg_suuport_pkg Body
CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private maintenance mode flag
    g_maintenance_mode BOOLEAN := FALSE;

    -- Private function for standard error messages
    FUNCTION get_error_message(
        p_code IN PLS_INTEGER
    )
    RETURN VARCHAR2
    IS
    BEGIN
        CASE p_code

            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student information';

            WHEN c_err_student_not_active THEN
                RETURN 'Student is not Active';

            WHEN c_err_course_full THEN
                RETURN 'Course is full';

            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score';

            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed independently';

            WHEN c_err_course_in_use THEN
                RETURN 'Course still has enrollments';

            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity is below active enrollments';

            WHEN c_err_maintenance_mode THEN
                RETURN 'Maintenance mode is enabled';

            WHEN c_err_gpa_too_low THEN
                RETURN 'Student GPA is too low for a 500-level course';

            ELSE
                RETURN 'Unknown application error';

        END CASE;
    END get_error_message;


    -- Raise application error with standardized message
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

--Test
SET SERVEROUTPUT ON;

DECLARE

BEGIN

    -- TEST 1: Course full error
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('TEST 1:');
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL');
            END IF;
    END;


    -- TEST 2: Maintenance mode error
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment operations are disabled'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 2:');
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL');
            END IF;
    END;


    -- TEST 3: Assignment 5 package functions
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 3:');

    DBMS_OUTPUT.PUT_LINE(
        'Round Score (87.3): ' ||
        reg_util_pkg.round_score(87.3)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Letter Grade (95): ' ||
        reg_util_pkg.letter_grade(95)
    );


    -- TEST 4: Maintenance mode
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 4:');

    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('Maintenance Mode: ON - PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Maintenance Mode: FAIL');
    END IF;

    trg_support_pkg.set_maintenance_mode(FALSE);

    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('Maintenance Mode: OFF - PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Maintenance Mode: FAIL');
    END IF;

END;
/
--=================================================
--END OF PHASE 1
--=================================================