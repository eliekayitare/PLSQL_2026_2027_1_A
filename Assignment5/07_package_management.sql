-- ===========================================
-- FILE    : 07_package_management.sql
-- Phase 5 : Package Management Script
-- Student : Melissa | ID: 28478
-- ===========================================
-- README ANSWER 4:
-- Changing a package BODY does not force
-- dependent objects to recompile because
-- Oracle tracks dependencies at the
-- SPECIFICATION level only. When only the
-- body changes, the public interface (spec)
-- stays identical, so Oracle knows callers
-- are still compatible and leaves them VALID.
-- Changing the SPECIFICATION can alter the
-- public interface (parameter types, names,
-- return types) which would break callers,
-- so Oracle marks all dependent objects
-- INVALID and recompiles them on next use.
-- This is why we can fix a bug in a package
-- body without touching any calling code.
-- ===========================================

SET SERVEROUTPUT ON


-- ===========================================
-- 5.2(a) List the four packages with status
--         and source line count
-- ===========================================
PROMPT === Package Objects (spec + body) ===
SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time,'DD-MON-YYYY HH24:MI') AS last_compiled
  FROM user_objects
 WHERE object_name IN (
       'REG_CONSTANTS_PKG','REG_UTIL_PKG',
       'REGISTRAR_PKG','REPORT_PKG')
 ORDER BY object_name, object_type;

PROMPT === Source lines per package ===
SELECT name, type,
       COUNT(*) AS source_lines
  FROM user_source
 WHERE name IN (
       'REG_CONSTANTS_PKG','REG_UTIL_PKG',
       'REGISTRAR_PKG','REPORT_PKG')
 GROUP BY name, type
 ORDER BY name, type;


-- ===========================================
-- 5.2(b) Show which packages depend on
--         reg_constants_pkg and reg_util_pkg
-- ===========================================
PROMPT === Dependencies on reg_constants_pkg ===
SELECT name, type, referenced_name, referenced_type
  FROM user_dependencies
 WHERE referenced_name = 'REG_CONSTANTS_PKG'
 ORDER BY name;

PROMPT === Dependencies on reg_util_pkg ===
SELECT name, type, referenced_name, referenced_type
  FROM user_dependencies
 WHERE referenced_name = 'REG_UTIL_PKG'
 ORDER BY name;


-- ===========================================
-- 5.2(c) Recompile registrar_pkg body and
--         confirm it is still VALID
-- ===========================================
PROMPT === Recompiling registrar_pkg body ===
ALTER PACKAGE registrar_pkg COMPILE BODY;

PROMPT === registrar_pkg status after recompile ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG'
 ORDER BY object_type;


-- ===========================================
-- 5.2(d) Retire old standalone Assignment 4
--         functions and procedures
-- ===========================================

-- First check no package still uses them
PROMPT === Dependencies on standalone objects ===
SELECT d.name         AS dependent_package,
       d.referenced_name AS standalone_object,
       d.referenced_type
  FROM user_dependencies d
 WHERE d.referenced_type IN ('FUNCTION','PROCEDURE')
   AND d.referenced_name IN (
       'FN_LETTER_GRADE','FN_STUDENT_NAME',
       'FN_SEATS_LEFT','FN_STUDENT_AVERAGE',
       'FN_CAN_ENROLL',
       'PR_LOG_ACTION','PR_ROUND_SCORE',
       'PR_ENROLL_STUDENT','PR_RECORD_SCORE',
       'PR_RECALCULATE_GPA',
       'PR_RECALCULATE_ALL_GPAS',
       'PR_COURSE_REPORT')
 ORDER BY d.referenced_name;

-- Drop the old standalone objects
PROMPT === Dropping standalone Assignment 4 objects ===
BEGIN
    FOR obj IN (
        SELECT object_name, object_type
          FROM user_objects
         WHERE object_type IN ('FUNCTION','PROCEDURE')
           AND object_name IN (
               'FN_LETTER_GRADE','FN_STUDENT_NAME',
               'FN_SEATS_LEFT','FN_STUDENT_AVERAGE',
               'FN_CAN_ENROLL',
               'PR_LOG_ACTION','PR_ROUND_SCORE',
               'PR_ENROLL_STUDENT','PR_RECORD_SCORE',
               'PR_RECALCULATE_GPA',
               'PR_RECALCULATE_ALL_GPAS',
               'PR_COURSE_REPORT')
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE
                'DROP ' || obj.object_type || ' ' || obj.object_name;
            DBMS_OUTPUT.PUT_LINE('Dropped: ' || obj.object_type
                || ' ' || obj.object_name);
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('Could not drop '
                    || obj.object_name || ': ' || SQLERRM);
        END;
    END LOOP;
END;
/

-- Final object list - should show packages only
PROMPT === Final USER_OBJECTS (functions and procedures only) ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION','PROCEDURE')
 ORDER BY object_type, object_name;

PROMPT === All packages VALID ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name IN (
       'REG_CONSTANTS_PKG','REG_UTIL_PKG',
       'REGISTRAR_PKG','REPORT_PKG')
 ORDER BY object_name, object_type;
