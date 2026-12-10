-- INSY 8311 | Assignment 5 Phase 5. Run after integration test and rollback.
SET SERVEROUTPUT ON SIZE UNLIMITED
PROMPT === Package objects and source line counts ===
SELECT object_name, object_type, status,
       (SELECT COUNT(*) FROM user_source s WHERE s.name = o.object_name) AS source_lines
FROM user_objects o
WHERE object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
  AND object_type IN ('PACKAGE','PACKAGE BODY')
ORDER BY object_name, object_type;

PROMPT === Package dependencies on constants and utilities ===
SELECT name AS dependent_object, type AS dependent_type, referenced_name, referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG')
ORDER BY referenced_name, name;

ALTER PACKAGE registrar_pkg COMPILE BODY;
SHOW ERRORS PACKAGE BODY registrar_pkg
SELECT object_name, object_type, status FROM user_objects
WHERE object_name = 'REGISTRAR_PKG' AND object_type IN ('PACKAGE','PACKAGE BODY');

PROMPT === Confirm no package depends on retired Assignment 4 standalone routines ===
SELECT name, type, referenced_name
FROM user_dependencies
WHERE referenced_type IN ('FUNCTION','PROCEDURE')
  AND type IN ('PACKAGE','PACKAGE BODY')
  AND referenced_name IN ('FN_LETTER_GRADE','FN_STUDENT_NAME','FN_SEATS_LEFT',
      'FN_STUDENT_AVERAGE','FN_CAN_ENROLL','PR_LOG_ACTION','PR_ROUND_SCORE',
      'PR_ENROLL_STUDENT','PR_RECORD_SCORE','PR_RECALCULATE_GPA',
      'PR_RECALCULATE_ALL_GPAS','PR_COURSE_REPORT')
ORDER BY referenced_name, name;

-- Dependency check above should return no PACKAGE rows. Drop dependent old
-- procedures first, then the old functions. Missing objects are ignored.
BEGIN
    FOR r IN (SELECT object_name, object_type FROM user_objects
              WHERE object_type IN ('FUNCTION','PROCEDURE')
                AND object_name IN ('PR_COURSE_REPORT','PR_RECALCULATE_ALL_GPAS',
                  'PR_RECALCULATE_GPA','PR_RECORD_SCORE','PR_ENROLL_STUDENT',
                  'PR_ROUND_SCORE','PR_LOG_ACTION','FN_CAN_ENROLL',
                  'FN_STUDENT_AVERAGE','FN_SEATS_LEFT','FN_STUDENT_NAME','FN_LETTER_GRADE')
              ORDER BY CASE object_type WHEN 'PROCEDURE' THEN 1 ELSE 2 END,
                       CASE object_name WHEN 'PR_COURSE_REPORT' THEN 1
                         WHEN 'PR_RECALCULATE_ALL_GPAS' THEN 2 WHEN 'PR_RECALCULATE_GPA' THEN 3
                         WHEN 'PR_RECORD_SCORE' THEN 4 WHEN 'PR_ENROLL_STUDENT' THEN 5
                         WHEN 'PR_ROUND_SCORE' THEN 6 WHEN 'PR_LOG_ACTION' THEN 7 ELSE 8 END)
    LOOP
        EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || DBMS_ASSERT.SIMPLE_SQL_NAME(r.object_name);
    END LOOP;
END;
/

PROMPT === Objects after retiring Assignment 4 standalone routines ===
SELECT object_name, object_type, status FROM user_objects
ORDER BY object_type, object_name;

-- README Q4: A package body change preserves the specification signature, so
-- callers remain compatible. A specification change changes public declarations
-- and can invalidate dependent objects that must be recompiled.
