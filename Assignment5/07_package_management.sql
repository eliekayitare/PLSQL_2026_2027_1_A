-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5 (Project): Registrar Module 2.0 - Packages
-- Phase 5.2 : Package management (7 pts)
-- Script    : 07_package_management.sql
-- Run as    : lecturer (XEPDB1), after 06_integration_test.sql
-- Author    : Cedrick Rukundo | ID: 27946
-- ============================================================
-- Script for the database administrator:
--   1. list the four packages with their status and size
--   2. show which packages depend on reg_constants_pkg and reg_util_pkg
--   3. recompile the body of registrar_pkg and check it is still VALID
--   4. retire the old standalone Assignment 4 objects
--      (check the dependencies first, then DROP, then list again)
-- Note: DROP is DDL and ends the current transaction by itself.
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

COLUMN object_name FORMAT A25
COLUMN object_type FORMAT A15
COLUMN status FORMAT A8
COLUMN name FORMAT A25
COLUMN type FORMAT A15
COLUMN referenced_name FORMAT A25
COLUMN referenced_type FORMAT A15

-- ------------------------------------------------------------
-- 1. The four packages (specification and body) with their status
--    and the number of source lines (from USER_SOURCE)
--    reg_constants_pkg has no body, so it shows one row only.
-- ------------------------------------------------------------
SELECT o.object_name, o.object_type, o.status, (SELECT COUNT(*) FROM user_source s WHERE  s.name = o.object_name
AND s.type = o.object_type) AS source_lines
FROM user_objects o
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY o.object_name, o.object_type;

-- ------------------------------------------------------------
-- 2. Dependencies: which packages use reg_constants_pkg and
--    reg_util_pkg?
-- ------------------------------------------------------------
SELECT referenced_name, name, type, referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY referenced_name, name, type;

-- ------------------------------------------------------------
-- 3. Recompile the body of registrar_pkg, then check the status
-- ------------------------------------------------------------
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM  user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- ------------------------------------------------------------
-- 4. Retire the old standalone Assignment 4 objects
-- ------------------------------------------------------------

-- 4a. Does any package still use them? (expected: no rows, count 0)
SELECT name, type, referenced_name, referenced_type
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
AND referenced_type IN ('FUNCTION', 'PROCEDURE')
AND referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER BY name, referenced_name;

SELECT COUNT(*) AS packages_using_old_objects
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
AND referenced_type IN ('FUNCTION', 'PROCEDURE')
AND referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- 4b. Drop them (only the 12 objects of Assignment 4; the old PROC_*
--     procedures of earlier assignments are not touched). The loop
--     drops what exists, so the script can be run again.
BEGIN
FOR r IN (SELECT object_name, object_type
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
AND object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER BY object_type, object_name) LOOP
EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
 DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
END LOOP;
END;
/

-- 4c. List the FUNCTION and PROCEDURE objects again
--     (the 12 Assignment 4 objects are gone)
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- 4d. The four packages must still be VALID after the drop
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
AND object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY object_name, object_type;
