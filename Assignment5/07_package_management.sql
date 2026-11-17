-- =====================================================================
-- Assignment 5 - Script 07 : package management (Phase 5.2)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- A script for the database administrator: inventory of the four
-- packages, their dependencies, a recompilation, and the safe
-- retirement of the old standalone Assignment 4 objects.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 1. The four packages (specification and body), their status and the
--    number of source lines of each (from USER_SOURCE)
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
-- 2. Which packages depend on reg_constants_pkg and reg_util_pkg
-- ---------------------------------------------------------------------
SELECT name            AS dependent_object,
       type            AS dependent_type,
       referenced_name AS depends_on,
       referenced_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER  BY referenced_name, name, type;

-- ---------------------------------------------------------------------
-- 3. Recompile only the body of registrar_pkg and show it is VALID
-- ---------------------------------------------------------------------
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'DD-MON-YYYY HH24:MI:SS') AS last_compiled
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- 4. Retire the standalone Assignment 4 objects
-- 4a. Who still uses them? The packages must not appear here. Only
--     other A4 objects may (e.g. PR_ENROLL_STUDENT uses FN_CAN_ENROLL),
--     and those are being dropped together.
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

-- the same check limited to packages: expected result "no rows selected"
SELECT name AS package_using_a4_object, type, referenced_name
FROM   user_dependencies
WHERE  type IN ('PACKAGE', 'PACKAGE BODY')
AND    referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                           'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                           'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- ---------------------------------------------------------------------
-- 4b. DROP them. The loop only drops objects that really exist, so the
--     script also runs without error on a database where they were
--     never created. Procedures first, then the functions they used.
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
-- 4c. USER_OBJECTS again: no FN_/PR_ objects left, the four packages
--     still VALID
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;
