-- ============================================================
-- Phase 5.2 : Package management (administrator script)
-- ============================================================
SET SERVEROUTPUT ON

-- 1. The four packages: status and source size
SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_source s
        WHERE  s.name = o.object_name AND s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND    o.object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
ORDER  BY o.object_name, o.object_type;

-- 2. Who depends on reg_constants_pkg and reg_util_pkg
SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    referenced_type = 'PACKAGE'
AND    name IN ('REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
ORDER  BY referenced_name, name, type;

-- 3. Recompile the body only; it must still be VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG';

-- 4. Retire the old standalone Assignment 4 objects
-- 4a. Standalone routines and whether any package still uses them
--     (a row in the last column means: DO NOT DROP yet)
SELECT o.object_name, o.object_type, o.status,
       (SELECT LISTAGG(DISTINCT d.name, ', ') WITHIN GROUP (ORDER BY d.name)
        FROM   user_dependencies d
        WHERE  d.referenced_name = o.object_name
        AND    d.referenced_type = o.object_type
        AND    d.type IN ('PACKAGE', 'PACKAGE BODY')) AS used_by_package
FROM   user_objects o
WHERE  o.object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY o.object_type, o.object_name;

-- 4b. Drop them. EDIT THE LIST to your Assignment 4 object names; an object is only
--     dropped when no package depends on it.
DECLARE
  TYPE t_names IS TABLE OF VARCHAR2(128);
  v_old t_names := t_names('ENROLL_STUDENT', 'RECORD_SCORE', 'RECALCULATE_GPA',
                           'CAN_ENROLL', 'LOG_ACTION', 'STUDENT_NAME',
                           'SEATS_LEFT', 'LETTER_GRADE', 'ROUND_SCORE',
                           'CALCULATE_TUITION');
  v_deps PLS_INTEGER;
BEGIN
  FOR i IN 1 .. v_old.COUNT LOOP
    FOR o IN (SELECT object_name, object_type FROM user_objects
              WHERE  object_name = v_old(i)
              AND    object_type IN ('FUNCTION', 'PROCEDURE'))
    LOOP
      SELECT COUNT(*) INTO v_deps FROM user_dependencies
      WHERE  referenced_name = o.object_name
      AND    referenced_type = o.object_type
      AND    type IN ('PACKAGE', 'PACKAGE BODY');
      IF v_deps = 0 THEN
        EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || o.object_type || ' ' || o.object_name);
      ELSE
        DBMS_OUTPUT.PUT_LINE('KEPT ' || o.object_name || ' (used by a package)');
      END IF;
    END LOOP;
  END LOOP;
END;
/

-- 4c. USER_OBJECTS again
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;