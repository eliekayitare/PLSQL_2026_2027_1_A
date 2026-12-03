-- =====================================================================
-- Assignment 5 - Script 07: Package Management (Phase 5.2)
-- Author : Mugisha Freddy | ID: 20251SEN002
-- DBA housekeeping script: inventories the four Registrar packages,
-- checks dependencies, recompiles registrar_pkg body, and safely drops
-- retired standalone Assignment 4 objects.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 1. Inventory specs and bodies for the four packages, status, and line counts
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
-- 2. Inspect objects depending on reg_constants_pkg and reg_util_pkg
-- ---------------------------------------------------------------------
SELECT name            AS dependent_object,
       type            AS dependent_type,
       referenced_name AS depends_on,
       referenced_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER  BY referenced_name, name, type;

-- ---------------------------------------------------------------------
-- 3. Recompile registrar_pkg body only and verify VALID state
-- ---------------------------------------------------------------------
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'DD-MON-YYYY HH24:MI:SS') AS last_compiled
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- 4. Retire legacy standalone Assignment 4 objects
-- 4a. Check remaining references before dropping. None of the new
--     packages should reference standalone FN_/PR_ objects.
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

-- Confirm zero dependencies from packages or package bodies (expected: no rows)
SELECT name AS package_using_a4_object, type, referenced_name
FROM   user_dependencies
WHERE  type IN ('PACKAGE', 'PACKAGE BODY')
AND    referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                           'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                           'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- ---------------------------------------------------------------------
-- 4b. Drop existing standalone objects safely (procedures first, then
--     functions), skipping cleanly if already absent.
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
-- 4c. Final object check: standalone A4 routines removed, packages VALID
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;