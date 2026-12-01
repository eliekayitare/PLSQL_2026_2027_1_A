--=================================================================
--Phase 1: trg_support_pkg, Error Codes and Maintenance Mode
--Name: Eric Kayihura D:29719
--=================================================================


-- ===========================================
-- PHASE 1.1: TRG_SUPPORT_PKG SPECIFICATION
-- Author: Eric Kayihura ID:29719
-- ===========================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    );

    FUNCTION is_maintenance_mode
    RETURN BOOLEAN;

END trg_support_pkg;
/


-- ===========================================
-- PHASE 1.2: TRG_SUPPORT_PKG PACKAGE BODY
--  Author: Eric Kayihura ID: 29719
-- ===========================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    g_maintenance_mode BOOLEAN := FALSE;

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
                RETURN 'Grade cannot be changed independently';

            WHEN c_err_course_in_use THEN
                RETURN 'Course has existing enrollments';

            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity is below active enrollments';

            WHEN c_err_maintenance_mode THEN
                RETURN 'Registrar maintenance mode is enabled';

            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA is too low for this course';

            ELSE
                RETURN 'Unknown application error';

        END CASE;
    END get_error_message;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_message VARCHAR2(2048);
    BEGIN
        v_message := get_error_message(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(
            p_code,
            v_message
        );
    END raise_error;

    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    )
    IS
    BEGIN
        g_maintenance_mode := p_on;
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode
    RETURN BOOLEAN
    IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/



SET SERVEROUTPUT ON;

DECLARE
BEGIN

-- TEST 1: Invalid student error
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Test student'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('TEST 1');

            IF SQLCODE =
               trg_support_pkg.c_err_invalid_student THEN

                DBMS_OUTPUT.PUT_LINE('PASS');
                DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
                DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);

            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
            END IF;
    END;


-- TEST 2: Course full error
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('TEST 2');

            IF SQLCODE =
               trg_support_pkg.c_err_course_full THEN

                DBMS_OUTPUT.PUT_LINE('PASS');
                DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
                DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);

            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
            END IF;
    END;


-- TEST 3: Assignment 5 utility functions
    DBMS_OUTPUT.PUT_LINE('TEST 3: REG_UTIL_PKG');

    DBMS_OUTPUT.PUT_LINE(
        'Rounded score: ' ||
        reg_util_pkg.round_score(87.3)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Letter grade: ' ||
        reg_util_pkg.letter_grade(87.5)
    );


-- TEST 4: Maintenance mode
    DBMS_OUTPUT.PUT_LINE('TEST 4: MAINTENANCE MODE');

    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Initially OFF');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Initially ON');
    END IF;

    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Successfully switched ON');
    END IF;

    trg_support_pkg.set_maintenance_mode(FALSE);
    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Successfully switched OFF');
    END IF;

END;
/
