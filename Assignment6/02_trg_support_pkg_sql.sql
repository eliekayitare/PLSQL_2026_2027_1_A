-- =============================================================================
-- PACKAGE: trg_support_pkg
-- Purpose: Shared trigger error constants, raise_error, and maintenance switch
-- Rules  : R1 to R11
-- Author : Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE trg_support_pkg IS
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL);
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION  is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS
    g_maintenance_mode BOOLEAN := FALSE;

    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student    THEN RETURN 'Invalid student';
            WHEN c_err_student_not_active THEN RETURN 'Student is not Active';
            WHEN c_err_course_full        THEN RETURN 'Course is full';
            WHEN c_err_invalid_score      THEN RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change       THEN RETURN 'Grade cannot be changed without a score change';
            WHEN c_err_course_in_use      THEN RETURN 'Course still has enrollments';
            WHEN c_err_capacity_too_low   THEN RETURN 'Capacity is below current Active enrollment count';
            WHEN c_err_maintenance_mode   THEN RETURN 'Enrollment maintenance mode is on';
            WHEN c_err_gpa_too_low        THEN RETURN 'GPA is below the 500-level course minimum';
            ELSE RETURN 'Registrar trigger rejected the change';
        END CASE;
    END error_text;

    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL) IS
        v_message VARCHAR2(2048);
    BEGIN
        v_message := error_text(p_code);
        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;
        RAISE_APPLICATION_ERROR(p_code, SUBSTR(v_message, 1, 2048));
    END raise_error;

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance_mode := NVL(p_on, FALSE);
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;
END trg_support_pkg;
/

SHOW ERRORS PACKAGE trg_support_pkg
SHOW ERRORS PACKAGE BODY trg_support_pkg

PROMPT === Phase 1 verification: raise_error and Assignment 5 utilities ===
DECLARE
BEGIN
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'test invalid student');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE=' || SQLCODE || ' | SQLERRM=' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('Test 1 (-20101): PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 1 (-20101): FAIL');
            END IF;
    END;

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE=' || SQLCODE || ' | SQLERRM=' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('Test 2 (-20103): PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 2 (-20103): FAIL');
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('round_score(87.3)=' || reg_util_pkg.round_score(87.3)
                         || ' | letter_grade(87.5)=' || reg_util_pkg.letter_grade(87.5));
END;
/