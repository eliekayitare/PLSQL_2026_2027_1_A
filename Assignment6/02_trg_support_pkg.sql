
-- =========================================================
-- INSY 8311 - ASSIGNMENT 6
-- Student Name: Gusenga Arnold
-- Student ID: 29820
-- Phase 1: Trigger Support Package
-- File: 02_trg_support_pkg.sql
-- =========================================================


-- =========================================================
-- PACKAGE SPECIFICATION
-- =========================================================

CREATE OR REPLACE PACKAGE trg_support_pkg IS

    -- Error code constants

    c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;


    -- Raise a standard application error

    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );


    -- Enable or disable maintenance mode

    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    );


    -- Check whether maintenance mode is enabled

    FUNCTION is_maintenance_mode
    RETURN BOOLEAN;


END trg_support_pkg;
/

SHOW ERRORS PACKAGE trg_support_pkg;


-- =========================================================
-- PACKAGE BODY
-- =========================================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

    -- Private maintenance flag
    -- Only package procedures can change this variable.

    g_maintenance_mode BOOLEAN := FALSE;


    -- -----------------------------------------------------
    -- PRIVATE FUNCTION: STANDARD ERROR MESSAGE
    -- -----------------------------------------------------

    FUNCTION error_message(
        p_code IN PLS_INTEGER
    ) RETURN VARCHAR2
    IS
    BEGIN

        CASE p_code

            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student details';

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
                RETURN 'Course capacity cannot be lower than active enrollments';

            WHEN c_err_maintenance_mode THEN
                RETURN 'Enrollment changes are blocked during maintenance mode';

            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA must be at least 3.0 for 500-level courses';

            ELSE
                RETURN 'Unknown application error';

        END CASE;

    END error_message;


    -- -----------------------------------------------------
    -- PROCEDURE: RAISE_ERROR
    -- -----------------------------------------------------

    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_message VARCHAR2(2000);
    BEGIN

        v_message := error_message(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(
            p_code,
            v_message
        );

    END raise_error;


    -- -----------------------------------------------------
    -- PROCEDURE: SET_MAINTENANCE_MODE
    -- -----------------------------------------------------

    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    )
    IS
    BEGIN

        g_maintenance_mode := p_on;

    END set_maintenance_mode;


    -- -----------------------------------------------------
    -- FUNCTION: IS_MAINTENANCE_MODE
    -- -----------------------------------------------------

    FUNCTION is_maintenance_mode
    RETURN BOOLEAN
    IS
    BEGIN

        RETURN g_maintenance_mode;

    END is_maintenance_mode;


END trg_support_pkg;
/

SHOW ERRORS PACKAGE BODY trg_support_pkg;


-- =========================================================
-- PHASE 1 TESTS
-- =========================================================

SET SERVEROUTPUT ON;


-- TEST 1: INVALID STUDENT ERROR

DECLARE
BEGIN

    BEGIN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Test invalid student'
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF SQLCODE =
               trg_support_pkg.c_err_invalid_student THEN

                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Invalid student error'
                );

                DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);

            ELSE

                DBMS_OUTPUT.PUT_LINE(
                    'FAIL: ' || SQLCODE || ' ' || SQLERRM
                );

            END IF;

    END;

END;
/


-- TEST 2: COURSE FULL ERROR

DECLARE
BEGIN

    BEGIN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF SQLCODE =
               trg_support_pkg.c_err_course_full THEN

                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Course full error'
                );

                DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);

            ELSE

                DBMS_OUTPUT.PUT_LINE(
                    'FAIL: ' || SQLCODE || ' ' || SQLERRM
                );

            END IF;

    END;

END;
/


-- TEST 3: MAINTENANCE MODE

BEGIN

    DBMS_OUTPUT.PUT_LINE(
        'Maintenance initially OFF: ' ||
        CASE
            WHEN trg_support_pkg.is_maintenance_mode
            THEN 'TRUE'
            ELSE 'FALSE'
        END
    );

    trg_support_pkg.set_maintenance_mode(TRUE);

    DBMS_OUTPUT.PUT_LINE(
        'Maintenance after ON: ' ||
        CASE
            WHEN trg_support_pkg.is_maintenance_mode
            THEN 'TRUE'
            ELSE 'FALSE'
        END
    );

    trg_support_pkg.set_maintenance_mode(FALSE);

    DBMS_OUTPUT.PUT_LINE(
        'Maintenance after OFF: ' ||
        CASE
            WHEN trg_support_pkg.is_maintenance_mode
            THEN 'TRUE'
            ELSE 'FALSE'
        END
    );

END;
/


-- TEST 4: ASSIGNMENT 5 UTILITY FUNCTIONS

BEGIN

    DBMS_OUTPUT.PUT_LINE(
        'Round score 87.3 = ' ||
        reg_util_pkg.round_score(87.3)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Letter grade 87.5 = ' ||
        reg_util_pkg.letter_grade(87.5)
    );

END;
/


-- =========================================================
-- END OF PHASE 1
-- =========================================================
