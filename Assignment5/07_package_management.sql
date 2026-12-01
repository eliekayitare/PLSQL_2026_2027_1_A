-- =====================================================================
-- FILE   : 07_package_management.sql   (Phase 5, for the DBA)
-- Project: INSY 8311 - Assignment 5 - Registrar Module 2.0
-- Author : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_name FORMAT A28
COLUMN referenced_name FORMAT A28
COLUMN name FORMAT A28

-- 1. The four packages (specification and body) with status and source lines
SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*) FROM user_source s
        WHERE  s.name = o.object_name AND s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND    o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY o.object_name, o.object_type;

-- 2. Which packages depend on reg_constants_pkg and reg_util_pkg
SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    name IN ('REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY referenced_name, name, type;

-- 3. Recompile the body of registrar_pkg and show it is still VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- 4. Retire the old standalone Assignment 4 routines
--    (only the 12 Registrar Module routines; other objects are not touched)

-- 4a. Does any package still use them? Expected: no rows.
SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
AND    referenced_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                           'PR_ENROLL_STUDENT', 'PR_LOG_ACTION',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_RECALCULATE_GPA',
                           'PR_RECORD_SCORE', 'PR_ROUND_SCORE', 'PR_COURSE_REPORT');

-- 4b. Drop them (DDL: it commits implicitly)
BEGIN
  FOR r IN (SELECT object_name, object_type
            FROM   user_objects
            WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
            AND    object_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                                   'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                                   'PR_ENROLL_STUDENT', 'PR_LOG_ACTION',
                                   'PR_RECALCULATE_ALL_GPAS', 'PR_RECALCULATE_GPA',
                                   'PR_RECORD_SCORE', 'PR_ROUND_SCORE', 'PR_COURSE_REPORT'))
  LOOP
    EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
    DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
  END LOOP;
END;
/

-- 4c. List the objects again: the four packages must still be VALID
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;