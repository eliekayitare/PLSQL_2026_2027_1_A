
-- =====================================================
-- ASSIGNMENT 5: PACKAGE MANAGEMENT
-- Phase 5.2
-- =====================================================

SET LINESIZE 200;
SET PAGESIZE 100;

-- 1. List the four packages, their status and source lines

SELECT
    o.object_name,
    o.object_type,
    o.status,
    COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
    ON o.object_name = s.name
   AND o.object_type = s.type
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND o.object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
GROUP BY
    o.object_name,
    o.object_type,
    o.status
ORDER BY
    o.object_name,
    o.object_type;


-- 2. Show dependencies on the constants and utility packages

SELECT
    name AS dependent_object,
    type AS dependent_type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY
    referenced_name,
    name;
-------------------------

-- 3. Recompile REGISTRAR_PKG body

ALTER PACKAGE registrar_pkg COMPILE BODY;

-- Verify package body status

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;
