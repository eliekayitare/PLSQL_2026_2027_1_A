-- =====================================================================
-- INSY 8311 - Assignment 5 : Registrar Module 2.0 (Packages)
-- Script  : 07_package_management.sql   (Phase 5.2)
-- Author  : Umubyeyi Alida | ID: 26459
-- Purpose : DBA script - inspect the packages, recompile, and retire
--           the standalone Assignment 4 objects safely.
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- 1) The four packages (spec and body), status and number of source lines
SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
        FROM   user_source s
        WHERE  s.name = o.object_name
        AND    s.type = o.object_type)   AS source_lines,
       TO_CHAR(o.last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS last_ddl
FROM   user_objects o
WHERE  o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                         'REGISTRAR_PKG', 'REPORT_PKG')
AND    o.object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER  BY o.object_name, o.object_type;

-- 2) Who depends on reg_constants_pkg and reg_util_pkg?
SELECT name            AS dependent_object,
       type            AS dependent_type,
       referenced_name AS depends_on
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    referenced_type = 'PACKAGE'
ORDER  BY referenced_name, name, type;

-- 3) Recompile the body of registrar_pkg and show it is still VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS last_ddl
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- 4) Retire the standalone Assignment 4 objects
-- 4a) The old objects that still exist
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND    object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                       'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                       'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                       'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                       'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER  BY object_type, object_name;

-- 4b) Does any PACKAGE still use them? (expected: no rows)
SELECT name AS package_name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  type IN ('PACKAGE', 'PACKAGE BODY')
AND    referenced_type IN ('FUNCTION', 'PROCEDURE')
AND    referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                           'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                           'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- (for information: the old objects only depend on each other)
SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  referenced_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY name;

-- 4c) DROP them. A loop over USER_OBJECTS drops only what exists, so the
--     script also runs without errors on a database that never had the
--     Assignment 4 objects.
BEGIN
   FOR r IN (SELECT object_name, object_type
             FROM   user_objects
             WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
             AND    object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                                    'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                                    'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                                    'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                                    'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'))
   LOOP
      EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
      DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
   END LOOP;
END;
/

-- 4d) What is left: the four packages, all VALID, no standalone routines
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;
