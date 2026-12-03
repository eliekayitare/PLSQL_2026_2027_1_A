-- =====================================================
-- FILE : 07_package_management.sql
-- Purpose : Package management and cleanup
-- Author : [Elaf Omer] | ID: [20251SEN471]
-- =====================================================

SET SERVEROUTPUT ON;

-- ==========================================
-- 1. FOUR PACKAGES - OBJECT STATUS
-- ==========================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
AND object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY object_name, object_type;


-- ==========================================
-- 2. NUMBER OF SOURCE LINES
-- ==========================================

SELECT name AS package_name,
       type AS object_type,
       COUNT(*) AS source_lines
FROM user_source
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
GROUP BY name, type
ORDER BY name, type;


-- ==========================================
-- 3. PACKAGE DEPENDENCIES
-- ==========================================

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY referenced_name, name;


-- ==========================================
--4. RECOMPILE REGISTRAR PACKAGE BODY
-- ==========================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;


-- ==========================================
-- 5. CHECK OLD STANDALONE ROUTINE DEPENDENCIES
-- ==========================================

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'FN_CAN_ENROLL',
    'FN_LETTER_GRADE',
    'FN_STUDENT_AVERAGE',
    'FN_STUDENT_NAME',
    'PR_ENROLL_STUDENT',
    'PR_LOG_ACTION',
    'PR_RECALCULATE_GPA',
    'PR_RECORD_SCORE',
    'PR_ROUND_SCORE'
)
ORDER BY referenced_name, name;


-- ==========================================
-- 6. RETIRE OLD STANDALONE ROUTINES
-- ==========================================

DECLARE
    v_dependency_count NUMBER;
BEGIN
    -- Do not drop routines if a package still uses them.
    SELECT COUNT(*)
    INTO v_dependency_count
    FROM user_dependencies
    WHERE referenced_name IN (
        'FN_CAN_ENROLL',
        'FN_LETTER_GRADE',
        'FN_STUDENT_AVERAGE',
        'FN_STUDENT_NAME',
        'PR_ENROLL_STUDENT',
        'PR_LOG_ACTION',
        'PR_RECALCULATE_GPA',
        'PR_RECORD_SCORE',
        'PR_ROUND_SCORE'
    )
    AND type IN ('PACKAGE', 'PACKAGE BODY');

    IF v_dependency_count > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Old routines are still referenced by packages. Review dependencies before dropping.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'No package depends on the old standalone routines.'
    );

    -- Drop procedures first.
    EXECUTE IMMEDIATE 'DROP PROCEDURE PR_ENROLL_STUDENT';
    EXECUTE IMMEDIATE 'DROP PROCEDURE PR_LOG_ACTION';
    EXECUTE IMMEDIATE 'DROP PROCEDURE PR_RECALCULATE_GPA';
    EXECUTE IMMEDIATE 'DROP PROCEDURE PR_RECORD_SCORE';
    EXECUTE IMMEDIATE 'DROP PROCEDURE PR_ROUND_SCORE';

    -- Drop functions.
    EXECUTE IMMEDIATE 'DROP FUNCTION FN_CAN_ENROLL';
    EXECUTE IMMEDIATE 'DROP FUNCTION FN_LETTER_GRADE';
    EXECUTE IMMEDIATE 'DROP FUNCTION FN_STUDENT_AVERAGE';
    EXECUTE IMMEDIATE 'DROP FUNCTION FN_STUDENT_NAME';

    DBMS_OUTPUT.PUT_LINE(
        'Old standalone routines retired successfully.'
    );

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(
            'Cleanup stopped: ' || SQLERRM
        );
        RAISE;
END;
/


-- ==========================================
-- 6. RETIRE REMAINING OLD PROCEDURE
-- ==========================================

DECLARE
BEGIN
    EXECUTE IMMEDIATE
        'DROP PROCEDURE PR_RECALCULATE_ALL_GPAS';

    DBMS_OUTPUT.PUT_LINE(
        'PR_RECALCULATE_ALL_GPAS retired successfully.'
    );
END;
/

-- ==========================================
-- 7. FINAL USER_OBJECTS LIST
-- ==========================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN (
    'PACKAGE',
    'PACKAGE BODY',
    'PROCEDURE',
    'FUNCTION'
)
ORDER BY object_type, object_name;

-- ==========================================
-- END OF PACKAGE MANAGEMENT
-- ==========================================

