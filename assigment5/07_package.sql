-- =====================================================================
-- Assignment 5 - Script 07: Package Management (Phase 5.2)
-- Author : Shumbusho Benjamin B | ID: 28841
-- Maintenance script: lists the four Registrar packages, checks object
-- dependencies, recompiles the registrar_pkg body, and removes retired
-- standalone Assignment 4 routines.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 1. List specs and bodies for the four packages, status, and line counts
-- ---------------------------------------------------------------------
SELECT o.object_name,
       o.object_type,
       o.status,
       COUNT(s.line) AS source_lines
FROM   user_objects o
       LEFT JOIN user_source s
              ON  s.name = o.object_name
              AND s.type = o.object_type
WHERE  o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                         'REGISTRAR_PKG', 'REPORT_PKG')
GROUP  BY o.object_name, o.object_type, o.status
ORDER  BY o.object_name, o.object_type;

-- ---------------------------------------------------------------------
-- 2. Check dependencies on reg_constants_pkg and reg_util_pkg
-- ---------------------------------------------------------------------
SELECT name            AS dependent_object,
       type            AS dependent_type,
       referenced_name AS depends_on,
       referenced_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER  BY referenced_name, name, type;

-- ---------------------------------------------------------------------
-- 3. Recompile only the registrar_pkg body and confirm VALID status
-- ---------------------------------------------------------------------
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'DD-MON-YYYY HH24:MI:SS') AS last_compiled
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- 4. Remove retired standalone Assignment 4 routines
-- 4a. Check for remaining references before dropping. None of the new
--     packages should depend on standalone FN_/PR_ routines.
-- ---------------------------------------------------------------------
SELECT name            AS dependent_object,
       type            AS dependent_type,
       referenced_name AS uses_a4_object
FROM   user_dependencies
WHERE  referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                           'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                           'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER  BY name;

-- Verify no package or package body depends on legacy A4 objects (expected: 0 rows)
SELECT name AS package_using_a4_object, type, referenced_name
FROM   user_dependencies
WHERE  type IN ('PACKAGE', 'PACKAGE BODY')
AND    referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                           'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                           'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- ---------------------------------------------------------------------
-- 4b. Drop legacy standalone objects safely (procedures first, then
--     functions), ignoring any that are already gone.
-- ---------------------------------------------------------------------
BEGIN
    FOR r IN (SELECT object_name, object_type
              FROM   user_objects
              WHERE  object_type IN ('PROCEDURE', 'FUNCTION')
              AND    object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                                     'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                                     'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                                     'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                                     'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
              ORDER  BY CASE object_type WHEN 'PROCEDURE' THEN 1 ELSE 2 END,
                        object_name)
    LOOP
        EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || LOWER(r.object_type) || ' ' || r.object_name);
    END LOOP;
END;
/

-- ---------------------------------------------------------------------
-- 4c. Final check: A4 standalone routines removed, packages VALID
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;
