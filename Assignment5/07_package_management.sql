--------------------------------------------------------------------------------
-- Script: 07_package_management.sql
-- Purpose: Inspect package metadata, dependencies, recompile body, and safely retire old standalone Assignment 4 functions and procedures
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;
SET LINESIZE 200;
SET PAGESIZE 100;

COLUMN object_name     FORMAT A25
COLUMN object_type     FORMAT A15
COLUMN status          FORMAT A10
COLUMN name            FORMAT A25
COLUMN type            FORMAT A15
COLUMN referenced_name FORMAT A25
COLUMN referenced_type FORMAT A15
COLUMN dependency_type FORMAT A15

-- 1. List the four packages (spec and body) with status and source line count
SELECT
    o.object_name,
    o.object_type,
    o.status,
    COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
    ON o.object_name = s.name
   AND o.object_type = s.type
WHERE o.object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

-- 2. Show from USER_DEPENDENCIES which packages depend on reg_constants_pkg and reg_util_pkg
SELECT
    name,
    type,
    referenced_name,
    referenced_type,
    dependency_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY referenced_name, name, type;

-- 3. Recompile registrar_pkg body and verify it remains VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- 4. Verify no package still depends on old standalone Assignment 4 objects
SELECT
    name,
    type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE referenced_name IN (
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
);

-- Drop the old standalone Assignment 4 functions and procedures safely
BEGIN
    FOR r_obj IN (
        SELECT object_name, object_type
        FROM user_objects
        WHERE object_type IN ('FUNCTION', 'PROCEDURE')
          AND object_name IN (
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
    ) LOOP
        EXECUTE IMMEDIATE 'DROP ' || r_obj.object_type || ' ' || r_obj.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || r_obj.object_type || ': ' || r_obj.object_name);
    END LOOP;
END;
/

-- 5. Final USER_OBJECTS listing confirming packages are VALID and standalone routines are retired
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;