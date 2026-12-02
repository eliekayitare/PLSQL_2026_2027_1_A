-- =====================================================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared logic for the triggers of Assignment 6:
--           one error-code constant per rule, one procedure that raises
--           every trigger error in the same format, and the maintenance
--           mode switch (R10).
-- Public  : c_err_invalid_student, c_err_student_not_active,
--           c_err_course_full, c_err_invalid_score, c_err_grade_change,
--           c_err_course_in_use, c_err_capacity_too_low,
--           c_err_maintenance_mode, c_err_gpa_too_low,
--           c_status_inactive, c_status_suspended, c_status_graduated,
--           c_enroll_dropped, c_audit_insert, c_audit_update, c_audit_delete,
--           raise_error, set_maintenance_mode, is_maintenance_mode
-- Private : g_maintenance_mode (flag), message_text (standard texts)
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- =====================================================================
CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- error codes (one per rule in the rules table)
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;  -- R1
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;  -- R3
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;  -- R4
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;  -- R5
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;  -- R6
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;  -- R9
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;  -- R9
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;  -- R10
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;  -- R11

    -- status values not already in reg_constants_pkg ('Active' is there)
    c_status_inactive        CONSTANT VARCHAR2(20) := 'Inactive';    -- R1
    c_status_suspended       CONSTANT VARCHAR2(20) := 'Suspended';   -- R1
    c_status_graduated       CONSTANT VARCHAR2(20) := 'Graduated';   -- R1
    c_enroll_dropped         CONSTANT VARCHAR2(20) := 'Dropped';     -- R8

    -- audit action codes (R7)
    c_audit_insert           CONSTANT CHAR(1) := 'I';
    c_audit_update           CONSTANT CHAR(1) := 'U';
    c_audit_delete           CONSTANT CHAR(1) := 'D';

    -- raise one of the codes above with its standard message + detail
    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL);

    -- R10 maintenance mode
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION  is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- private flag: can only be changed through set_maintenance_mode
    g_maintenance_mode BOOLEAN := FALSE;

    -- -----------------------------------------------------------------
    -- message_text (private)
    -- Purpose : standard text for each error code
    -- Params  : p_code - one of the c_err_* constants
    -- -----------------------------------------------------------------
    FUNCTION message_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN c_err_invalid_student    THEN 'Invalid student data'
                   WHEN c_err_student_not_active THEN 'Student is not active'
                   WHEN c_err_course_full        THEN 'Course is full'
                   WHEN c_err_invalid_score      THEN 'Invalid score'
                   WHEN c_err_grade_change       THEN 'Grade cannot be changed on its own'
                   WHEN c_err_course_in_use      THEN 'Course is still in use'
                   WHEN c_err_capacity_too_low   THEN 'Capacity too low'
                   WHEN c_err_maintenance_mode   THEN 'Enrollments are in maintenance mode'
                   WHEN c_err_gpa_too_low        THEN 'GPA too low'
                   ELSE 'Registrar rule violated'
               END;
    END message_text;

    -- -----------------------------------------------------------------
    -- raise_error
    -- Purpose : RAISE_APPLICATION_ERROR with '<standard text>: <detail>'
    -- Params  : p_code (a c_err_* constant), p_detail (optional)
    -- -----------------------------------------------------------------
    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        RAISE_APPLICATION_ERROR(
            p_code,
            message_text(p_code)
            || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END);
    END raise_error;

    -- -----------------------------------------------------------------
    -- set_maintenance_mode / is_maintenance_mode   (R10)
    -- -----------------------------------------------------------------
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

SHOW ERRORS PACKAGE BODY trg_support_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- Package test (before any trigger exists)
-- ---------------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    PROCEDURE check_code(p_label IN VARCHAR2, p_expected IN PLS_INTEGER,
                         p_code IN PLS_INTEGER, p_msg IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_label || ': SQLCODE = ' || p_code);
        DBMS_OUTPUT.PUT_LINE('   SQLERRM = ' || p_msg);
        DBMS_OUTPUT.PUT_LINE('   ' || CASE WHEN p_code = p_expected
                                           THEN 'PASS (equals the constant ' || p_expected || ')'
                                           ELSE 'FAIL' END);
    END check_code;
BEGIN
    -- test 1: course full
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    'CS202 has 25 of 25 seats taken');
        DBMS_OUTPUT.PUT_LINE('Test 1: FAIL - no error raised');
    EXCEPTION
        WHEN OTHERS THEN
            check_code('Test 1 c_err_course_full', trg_support_pkg.c_err_course_full,
                       SQLCODE, SQLERRM);
    END;

    -- test 2: GPA too low
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    'CS501 needs a GPA of 3.0, student has 2.75');
        DBMS_OUTPUT.PUT_LINE('Test 2: FAIL - no error raised');
    EXCEPTION
        WHEN OTHERS THEN
            check_code('Test 2 c_err_gpa_too_low', trg_support_pkg.c_err_gpa_too_low,
                       SQLCODE, SQLERRM);
    END;

    -- test 3: maintenance mode switch
    DBMS_OUTPUT.PUT_LINE('Maintenance mode at start : '
        || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(TRUE) : '
        || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(FALSE): '
        || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
END;
/

-- Assignment 5 helpers still work
SELECT reg_util_pkg.round_score(87.3)    AS round_87_3,    -- 87.5
       reg_util_pkg.round_score(87.2)    AS round_87_2,    -- 87
       reg_util_pkg.letter_grade(87.5)   AS grade_87_5,    -- B
       reg_util_pkg.letter_grade(90)     AS grade_90,      -- A
       reg_util_pkg.letter_grade(59.5)   AS grade_59_5,    -- F
       reg_util_pkg.letter_grade(NULL)   AS grade_null     -- NULL
FROM   dual;
