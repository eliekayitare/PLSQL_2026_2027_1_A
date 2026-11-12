/* ============================================================================
   ASSIGNMENT 5 - REGISTRAR MODULE 2.0 (PACKAGES)
   Script  : 07_package_management.sql   (Phase 5.2 - package management)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   Audience: database administrator
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_name     FORMAT A24
COLUMN object_type     FORMAT A13
COLUMN status          FORMAT A8
COLUMN name            FORMAT A24
COLUMN type            FORMAT A13
COLUMN referenced_name FORMAT A24
COLUMN referenced_type FORMAT A13

-- ----------------------------------------------------------------------------
-- 1. The four packages: specification and body, status, source lines
-- ----------------------------------------------------------------------------
PROMPT === 1. Packages, status and number of source lines ===
SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
          FROM user_source s
         WHERE s.name = o.object_name
           AND s.type = o.object_type)       AS source_lines,
       TO_CHAR(o.last_ddl_time, 'YYYY-MM-DD HH24:MI') AS last_ddl
  FROM user_objects o
 WHERE o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                         'REGISTRAR_PKG', 'REPORT_PKG')
 ORDER BY DECODE(o.object_name, 'REG_CONSTANTS_PKG', 1, 'REG_UTIL_PKG', 2,
                                'REGISTRAR_PKG', 3, 4),
          o.object_type;

-- ----------------------------------------------------------------------------
-- 2. Who depends on reg_constants_pkg and reg_util_pkg
-- ----------------------------------------------------------------------------
PROMPT === 2. Dependencies on REG_CONSTANTS_PKG and REG_UTIL_PKG ===
SELECT name, type, referenced_name, referenced_type
  FROM user_dependencies
 WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
 ORDER BY referenced_name, name, type;

-- ----------------------------------------------------------------------------
-- 3. Recompile the body of registrar_pkg and show it is still VALID
-- ----------------------------------------------------------------------------
PROMPT === 3. Recompile REGISTRAR_PKG body ===
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS last_ddl
  FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG'
 ORDER BY object_type;

-- ----------------------------------------------------------------------------
-- 4. Retire the old standalone Assignment 4 objects
-- ----------------------------------------------------------------------------
PROMPT === 4a. Old standalone objects still in the schema ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
   AND object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                       'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                       'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                       'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                       'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
 ORDER BY object_type, object_name;

PROMPT === 4b. Packages that still use an old object (expect no rows) ===
SELECT name, type, referenced_name
  FROM user_dependencies
 WHERE type IN ('PACKAGE', 'PACKAGE BODY')
   AND referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                           'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                           'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

PROMPT === 4c. Other objects that use them (only the old objects themselves) ===
SELECT name, type, referenced_name
  FROM user_dependencies
 WHERE referenced_type IN ('FUNCTION', 'PROCEDURE')
   AND referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                           'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                           'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
 ORDER BY name, referenced_name;

PROMPT === 4d. DROP the old objects ===
-- Only the objects that actually exist are dropped, so this script also runs
-- without error on a fresh database that never had the Assignment 4 objects.
-- Callers are dropped before the objects they call (dependency order).
BEGIN
  FOR r IN (SELECT object_name, object_type
              FROM user_objects
             WHERE object_type IN ('FUNCTION', 'PROCEDURE')
               AND object_name IN ('PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT',
                                   'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                                   'PR_RECALCULATE_GPA', 'PR_ROUND_SCORE',
                                   'PR_LOG_ACTION', 'FN_CAN_ENROLL',
                                   'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
                                   'FN_STUDENT_NAME', 'FN_LETTER_GRADE')
             ORDER BY CASE WHEN object_name LIKE 'PR\_%' ESCAPE '\' THEN 1 ELSE 2 END,
                      object_name)
  LOOP
    EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
    DBMS_OUTPUT.PUT_LINE('Dropped ' || LOWER(r.object_type) || ' ' || r.object_name);
  END LOOP;
END;
/

PROMPT === 4e. Functions, procedures and packages after the clean-up ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
 ORDER BY object_type, object_name;
