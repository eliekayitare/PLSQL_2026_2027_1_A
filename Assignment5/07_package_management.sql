-- ===========================================================
-- FILE   : 07_package_management.sql
-- PHASE  : 5.2
-- AUTHOR : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================================
SET SERVEROUTPUT ON
SET LINESIZE 200


PROMPT === 1. Package Status and Source Lines ===
SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_source s 
        WHERE s.name = o.object_name AND s.type = o.object_type) AS source_lines
FROM user_objects o
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY o.object_name, o.object_type;


PROMPT === 2. Dependencies on reg_constants_pkg and reg_util_pkg ===
SELECT name AS dependent_object, referenced_name, referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY name;


PROMPT === 3. Recompiling registrar_pkg ===
ALTER PACKAGE registrar_pkg COMPILE BODY;
SELECT object_name, object_type, status 
FROM user_objects 
WHERE object_name = 'REGISTRAR_PKG';


PROMPT === 4. Retiring old standalone objects ===
-- Drop 
BEGIN
    FOR r IN (SELECT object_name, object_type FROM user_objects 
              WHERE object_type IN ('FUNCTION', 'PROCEDURE')
              AND (object_name LIKE 'FN_%' OR object_name LIKE 'PR_%')) LOOP
        EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped: ' || r.object_name);
    END LOOP;
END;
/

PROMPT === 5. Remaining Functions and Procedures ===
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
AND (object_name LIKE 'FN_%' OR object_name LIKE 'PR_%');

-- Show the final package list
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
AND object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY object_name;