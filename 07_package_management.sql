-- ===========================================
-- PHASE 5.2: Package management (script for the database administrator)
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- 1. The four packages (specification and body) with status and number of source lines
COLUMN object_name FORMAT a22
SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_source s
        WHERE  s.name = o.object_name AND s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND    o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY o.object_name, o.object_type;

-- 2. Which packages depend on reg_constants_pkg and reg_util_pkg
COLUMN name FORMAT a22
COLUMN referenced_name FORMAT a22
SELECT referenced_name, name, type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY referenced_name, name, type;

-- 3. Recompile the body of registrar_pkg and show that it is still VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- 4. Retire the old Assignment 4 standalone functions and procedures
-- 4a. Does any package still use them? (expect no rows)
SELECT name AS package_name, type, referenced_name AS old_object
FROM   user_dependencies
WHERE  name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
AND    referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                           'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                           'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
                           'PR_COURSE_REPORT');

-- 4b. Drop them (an object that is already gone is skipped, so the script can be re-run)
DECLARE
  TYPE t_names IS TABLE OF VARCHAR2(30);
  v_functions  t_names := t_names('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                                  'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL');
  v_procedures t_names := t_names('PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                                  'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                                  'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');
BEGIN
  FOR i IN 1 .. v_functions.COUNT LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP FUNCTION ' || v_functions(i);
      DBMS_OUTPUT.PUT_LINE('Dropped function  ' || v_functions(i));
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE = -4043 THEN
          DBMS_OUTPUT.PUT_LINE('Not found (skipped) ' || v_functions(i));
        ELSE
          RAISE;
        END IF;
    END;
  END LOOP;

  FOR i IN 1 .. v_procedures.COUNT LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP PROCEDURE ' || v_procedures(i);
      DBMS_OUTPUT.PUT_LINE('Dropped procedure ' || v_procedures(i));
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE = -4043 THEN
          DBMS_OUTPUT.PUT_LINE('Not found (skipped) ' || v_procedures(i));
        ELSE
          RAISE;
        END IF;
    END;
  END LOOP;
END;
/

-- 4c. Remaining functions and procedures
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- 4d. The packages must still be valid after the clean-up
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY')
AND    object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY object_name, object_type;
