-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0 - Packages
-- Phase 5.2: Package Management (7 pts)
-- Script : 07_package_management.sql
-- Run as : HUSSINA (XEPDB1)
-- Author : Umutoni Hussina | ID: 28222
-- ============================================================

SET LINESIZE 200
SET PAGESIZE 100

-- ============================================================
-- 7.1 List all four package specifications and bodies.
-- ============================================================
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
ORDER BY object_name, object_type;

-- ============================================================
-- 7.2 Count source lines for each package specification/body.
-- ============================================================
SELECT name, type, COUNT(*) AS source_lines
FROM user_source
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
GROUP BY name, type
ORDER BY name, type;

-- ============================================================
-- 7.3 Show packages that depend on constants and utility packages.
-- ============================================================
SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY referenced_name, name;

-- ============================================================
-- 7.4 Recompile registrar_pkg body and confirm VALID status.
-- ============================================================
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- ============================================================
-- 7.5 Inventory old standalone functions and procedures.
-- belong to Assignment 4 and checked their dependencies.
-- ============================================================
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- ============================================================
-- 7.6 Check whether any package still depends on old standalone
-- functions/procedures. The result should be reviewed before DROP.
-- ============================================================
SELECT name AS dependent_package,
       type AS dependent_type,
       referenced_name AS referenced_standalone_object,
       referenced_type
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND referenced_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY referenced_name, name;

-- ============================================================
-- 7.7 RETIREMENT STEP
-- and confirming no package depends on them, add one DROP statement
-- per confirmed old object, for example:
-- DROP FUNCTION old_function_name;
-- DROP PROCEDURE old_procedure_name;
-- functions/procedures. Finally rerun the inventory query in 7.5.
-- ============================================================
