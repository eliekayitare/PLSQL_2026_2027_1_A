-- ===========================================
-- Purpose : Packaga managment
-- Author : MUGISHA INTWALI Prince | ID: 20253sen036
-- ===========================================

SET SERVEROUTPUT ON;
SET LINESIZE 200;
SET PAGESIZE 100;

PROMPT ==========================================
PROMPT 1. PACKAGE OBJECTS AND THEIR STATUS
PROMPT ==========================================

SELECT
    o.OBJECT_NAME,
    o.OBJECT_TYPE,
    o.STATUS,
    NVL(s.SOURCE_LINES, 0) AS SOURCE_LINES
FROM USER_OBJECTS o
LEFT JOIN (
    SELECT
        NAME,
        TYPE,
        COUNT(*) AS SOURCE_LINES
    FROM USER_SOURCE
    WHERE TYPE IN ('PACKAGE', 'PACKAGE BODY')
    GROUP BY NAME, TYPE
) s
    ON s.NAME = o.OBJECT_NAME
   AND s.TYPE = o.OBJECT_TYPE
WHERE o.OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
  AND o.OBJECT_NAME IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
ORDER BY o.OBJECT_NAME, o.OBJECT_TYPE;


PROMPT
PROMPT ==========================================
PROMPT 2. PACKAGE DEPENDENCIES
PROMPT ==========================================

SELECT
    NAME AS DEPENDENT_PACKAGE,
    TYPE AS DEPENDENT_TYPE,
    REFERENCED_NAME,
    REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
AND TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY REFERENCED_NAME, NAME, TYPE;


PROMPT
PROMPT ==========================================
PROMPT 3. RECOMPILE REGISTRAR PACKAGE BODY
PROMPT ==========================================

ALTER PACKAGE registrar_pkg COMPILE BODY;


PROMPT
PROMPT Registrar package status after recompilation:

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG'
AND OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY OBJECT_TYPE;


PROMPT
PROMPT ==========================================
PROMPT 4. CHECK DEPENDENCIES BEFORE RETIREMENT
PROMPT ==========================================

SELECT
    NAME AS DEPENDENT_OBJECT,
    TYPE AS DEPENDENT_TYPE,
    REFERENCED_NAME AS OLD_OBJECT,
    REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_NAME IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL',
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA',
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
AND TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY REFERENCED_NAME, NAME;


PROMPT
PROMPT ==========================================
PROMPT 5. VERIFY NO PACKAGE USES OLD OBJECTS
PROMPT ==========================================

DECLARE
    v_dependency_count NUMBER;
BEGIN

    SELECT COUNT(*)
    INTO v_dependency_count
    FROM USER_DEPENDENCIES
    WHERE REFERENCED_NAME IN (
        'FN_LETTER_GRADE',
        'FN_STUDENT_NAME',
        'FN_SEATS_LEFT',
        'FN_STUDENT_AVERAGE',
        'FN_CAN_ENROLL',
        'PR_LOG_ACTION',
        'PR_ROUND_SCORE',
        'PR_ENROLL_STUDENT',
        'PR_RECORD_SCORE',
        'PR_RECALCULATE_GPA',
        'PR_RECALCULATE_ALL_GPAS',
        'PR_COURSE_REPORT'
    )
    AND TYPE IN ('PACKAGE', 'PACKAGE BODY');

    IF v_dependency_count > 0 THEN

        DBMS_OUTPUT.PUT_LINE(
            'STOP: Some packages still depend on old standalone objects.'
        );

        RAISE_APPLICATION_ERROR(
            -20001,
            'Cannot retire standalone objects while package dependencies exist.'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: No package depends on the old standalone objects.'
        );

    END IF;

END;
/

PROMPT
PROMPT ==========================================
PROMPT 6. DROP OLD STANDALONE PROCEDURES
PROMPT ==========================================

DROP PROCEDURE pr_course_report;
DROP PROCEDURE pr_recalculate_all_gpas;
DROP PROCEDURE pr_recalculate_gpa;
DROP PROCEDURE pr_record_score;
DROP PROCEDURE pr_enroll_student;
DROP PROCEDURE pr_round_score;
DROP PROCEDURE pr_log_action;


PROMPT
PROMPT ==========================================
PROMPT 7. DROP OLD STANDALONE FUNCTIONS
PROMPT ==========================================

DROP FUNCTION fn_can_enroll;
DROP FUNCTION fn_student_average;
DROP FUNCTION fn_seats_left;
DROP FUNCTION fn_student_name;
DROP FUNCTION fn_letter_grade;


PROMPT
PROMPT ==========================================
PROMPT 8. FINAL DATABASE OBJECT LIST
PROMPT ==========================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS,
    CREATED,
    LAST_DDL_TIME
FROM USER_OBJECTS
ORDER BY OBJECT_TYPE, OBJECT_NAME;


PROMPT
PROMPT ==========================================
PROMPT 9. FINAL PACKAGE STATUS
PROMPT ==========================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY OBJECT_NAME, OBJECT_TYPE;

PROMPT
PROMPT DBA MAINTENANCE SCRIPT COMPLETED.
PROMPT ==========================================