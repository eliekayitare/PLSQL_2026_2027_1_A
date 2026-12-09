-- ===========================================
-- script  : 07_package_management
-- purpose : verify package object validity after all packages are compiled
-- author  : David Iyera
-- id      : 28055
-- ===========================================

SET SERVEROUTPUT ON;

-- List all package specs and bodies with their status
SELECT object_name, object_type, status, last_ddl_time
  FROM user_objects
 WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
   AND object_name IN (
       'REG_CONSTANTS_PKG',
       'REG_UTIL_PKG',
       'REGISTRAR_PKG',
       'REPORT_PKG'
   )
 ORDER BY object_name, object_type;

-- Show any compilation errors
SELECT name, type, sequence, line, position, text
  FROM user_errors
 WHERE name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
 ORDER BY name, sequence;

-- Grant execute rights to PUBLIC (adjust role name as required by your schema)
-- GRANT EXECUTE ON reg_constants_pkg TO PUBLIC;
-- GRANT EXECUTE ON reg_util_pkg       TO PUBLIC;
-- GRANT EXECUTE ON registrar_pkg      TO PUBLIC;
-- GRANT EXECUTE ON report_pkg         TO PUBLIC;
