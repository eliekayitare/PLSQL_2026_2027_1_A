- File: 07_package_management.sql
-- Phase 5.2: Package inspection, recompilation, and retirement of standalone objects
-- ============================================================================
Author:murisa francine
ID:2O252SEN235
SET SERVEROUTPUT ON 

-- 1. List the four packages (spec and body), status, and line counts
SELECT
    o.object_name,
    o.object_type,
    o.status,
    COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
    ON s.name = o.object_name
   AND s.type = o.object_type
WHERE o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
  AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

-- 2. Dependencies on reg_constants_pkg and reg_util_pkg
SELECT
    name,
    type,
    referenced_name,
    referenced_type,
    dependency_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY referenced_name, name, type;

-- 3. Recompile registrar_pkg body and confirm VALID status
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
  AND object_type = 'PACKAGE BODY';

-- 4. Check dependencies on standalone functions/procedures before dropping
SELECT
    d.referenced_name,
    d.referenced_type,
    d.name AS dependent_name,
    d.type AS dependent_type
FROM user_dependencies d
JOIN user_objects o
    ON o.object_name = d.referenced_name
   AND o.object_type = d.referenced_type
WHERE o.object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY d.referenced_name, d.name;

-- 5. Drop old standalone functions and procedures (adjust names to match Assignment 4)
DECLARE
    CURSOR c_objs IS
        SELECT object_name, object_type
        FROM user_objects
        WHERE object_type IN ('FUNCTION', 'PROCEDURE')
        ORDER BY object_type, object_name;
BEGIN
    FOR r IN c_objs LOOP
        EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ': ' || r.object_name);
    END LOOP;
END;
/

-- 6. Final list of user_objects
SELECT
    object_name,
    object_type,
    status
FROM user_objects
ORDER BY object_type, object_name;


