-- ===========================================
-- SCRIPT  : 07_package_management.sql (Phase 5.2)
-- Purpose : DBA script: package inventory, dependencies, recompile,
--           and retirement of the old Assignment 4 standalone routines
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK ON

COLUMN object_name       FORMAT A25
COLUMN object_type       FORMAT A15
COLUMN name              FORMAT A25
COLUMN type              FORMAT A15
COLUMN referenced_name   FORMAT A25
COLUMN referenced_type   FORMAT A15

PROMPT === 5.2a The four packages: status and source lines ===
SELECT o.object_name, o.object_type, o.status, COUNT(s.line) AS source_lines
FROM   user_objects o
LEFT JOIN user_source s ON s.name = o.object_name AND s.type = o.object_type
WHERE  o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

PROMPT === 5.2b Packages that depend on reg_constants_pkg and reg_util_pkg ===
SELECT referenced_name, name, type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    name <> referenced_name
AND    type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY referenced_name, name, type;

PROMPT === 5.2c Recompile the body of registrar_pkg ===
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

PROMPT === 5.2d Does any package still use the old standalone routines? (expected: no rows) ===
SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  type IN ('PACKAGE', 'PACKAGE BODY')
AND    referenced_type IN ('FUNCTION', 'PROCEDURE')
AND    referenced_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                           'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT', 'PR_LOG_ACTION',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_RECALCULATE_GPA',
                           'PR_RECORD_SCORE', 'PR_ROUND_SCORE');

PROMPT === 5.2e Drop the old Assignment 4 routines (only if no package uses them) ===
DECLARE
  v_users   NUMBER;
  v_dropped NUMBER := 0;
BEGIN
  FOR r IN (SELECT object_name, object_type
            FROM   user_objects
            WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
            AND    object_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                                   'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                                   'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT', 'PR_LOG_ACTION',
                                   'PR_RECALCULATE_ALL_GPAS', 'PR_RECALCULATE_GPA',
                                   'PR_RECORD_SCORE', 'PR_ROUND_SCORE')
            ORDER BY object_type, object_name) LOOP
    SELECT COUNT(*) INTO v_users
    FROM   user_dependencies
    WHERE  referenced_name = r.object_name
    AND    referenced_type = r.object_type
    AND    type IN ('PACKAGE', 'PACKAGE BODY');

    IF v_users = 0 THEN
      EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
      v_dropped := v_dropped + 1;
      DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
    ELSE
      DBMS_OUTPUT.PUT_LINE('KEPT ' || r.object_type || ' ' || r.object_name
                           || ' (a package still uses it)');
    END IF;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE(v_dropped || ' old routines dropped.');
END;
/

PROMPT === 5.2f Objects after the cleanup ===
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;

PROMPT === Extra for README question 4: body change leaves the callers VALID ===
ALTER PACKAGE reg_util_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY object_name, object_type;