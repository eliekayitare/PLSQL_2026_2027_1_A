--phase 5.2 Package management
-- Purpose: DBA checks on the four packages and retirement of the standalone Assignment 4 functions and procedures

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_name FORMAT A22
COLUMN name FORMAT A22
COLUMN referenced_name FORMAT A22 
-- 1. The four packages: spec and body, status, source lines
SELECT o.object_name, o.object_type, o.status, (SELECT COUNT(*) FROM user_source s
WHERE s.name = o.object_name AND s.type = o.object_type) AS source_lines FROM user_objects o
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY') AND o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
'REGISTRAR_PKG', 'REPORT_PKG') ORDER BY o.object_name, o.object_type;
-- 2. Who depends on reg_constants_pkg and reg_util_pkg
SELECT referenced_name, name, type FROM user_dependencies WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND referenced_type = 'PACKAGE' ORDER BY referenced_name, name, type;
-- 3. Recompile registrar_pkg body and show it is still VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;
SELECT object_name, object_type, status FROM user_objects WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;
-- 4. Retire the old standalone functions and procedures
-- 4a. What is there, and does any package still use it?
SELECT object_name, object_type, status FROM user_objects WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;
SELECT d.name AS package_name, d.type, d.referenced_name AS standalone_object FROM user_dependencies d
WHERE d.referenced_type IN ('FUNCTION', 'PROCEDURE') AND d.type IN ('PACKAGE', 'PACKAGE BODY')
AND d.name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG');
 
-- 4b. Drop each standalone routine that no package depends on
BEGIN
FOR r IN (SELECT object_name, object_type FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')) LOOP
DECLARE
v_used NUMBER;
BEGIN
SELECT COUNT(*) INTO v_used FROM user_dependencies WHERE referenced_name = r.object_name
AND referenced_type = r.object_type AND type IN ('PACKAGE', 'PACKAGE BODY');
IF v_used = 0 THEN
EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' "' || r.object_name || '"';
DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
ELSE
DBMS_OUTPUT.PUT_LINE('KEPT (used by a package): ' || r.object_name);
END IF;
END;
END LOOP;
END;
/
-- 4c. Final state
SELECT object_name, object_type, status FROM user_objects WHERE object_type 
IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY') ORDER BY object_type, object_name;
