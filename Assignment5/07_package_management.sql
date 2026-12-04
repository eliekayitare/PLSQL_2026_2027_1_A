SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE MANAGEMENT (Phase 5.2)
-- Purpose : DBA script: inspect the four packages, check dependencies, recompile
--           registrar_pkg and retire the standalone Assignment 4 objects
-- Rules   : R9 (nothing here touches data)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- Run this script only after 06_integration_test.sql: the DROP statements are DDL and
-- DDL commits. Dictionary names are stored in capital letters.

-- 1. The four packages (specification and body) with their status and number of source lines
SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
        FROM   user_source s
        WHERE  s.name = o.object_name
        AND    s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND    o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY o.object_name, o.object_type;

-- 2. Which packages depend on reg_constants_pkg and reg_util_pkg
SELECT referenced_name AS used_package,
       name            AS dependent_object,
       type            AS dependent_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    referenced_type = 'PACKAGE'
AND    type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY referenced_name, name, type;

-- 3. Recompile the body of registrar_pkg and show that it is still VALID.
-- (Recompiling discards the package state in this session: if the next call to the package
-- raises ORA-04068, simply run the call again.)
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- 4a. Before retiring the old standalone objects: does any package still use them?
-- This query must return no rows.
SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  type IN ('PACKAGE', 'PACKAGE BODY')
AND    referenced_type IN ('FUNCTION', 'PROCEDURE')
AND    referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                           'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                           'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- 4b. Drop them. The loop drops only the objects that exist, so the script also runs without
-- error on a fresh database where Assignment 4 was never created.
BEGIN
    FOR o IN (SELECT object_name, object_type
              FROM   user_objects
              WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
              AND    object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                                     'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                                     'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                                     'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
              ORDER BY object_type DESC, object_name) LOOP
        EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || o.object_type || ' ' || o.object_name);
    END LOOP;
END;
/

-- 4c. List the objects of the schema again: the standalone functions and procedures are gone
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;
