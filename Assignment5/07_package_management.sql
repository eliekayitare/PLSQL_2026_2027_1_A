```sql
-- ============================================================
-- 07_package_management.sql (Phase 5.2: DBA & Retirement)
-- AUCA Course: INSY 8311
-- NMAMES: INEMA MARIE MERVEILLE  ID: 29137
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 1. LIST ALL FOUR PACKAGES WITH STATUS AND LINE COUNT
-- ============================================================

SELECT
    o.object_name,
    o.object_type,
    o.status,
    COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
    ON s.name = o.object_name
   AND s.type = o.object_type
WHERE o.object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY
    o.object_name,
    o.object_type,
    o.status
ORDER BY
    o.object_name,
    o.object_type;

-- ============================================================
-- 2. SHOW DEPENDENCIES ON REG_CONSTANTS_PKG AND REG_UTIL_PKG
-- ============================================================

SELECT
    name AS dependent_object,
    type AS dependent_type,
    referenced_name AS depends_on,
    referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY
    referenced_name,
    name,
    type;

-- ============================================================
-- 3. RECOMPILE REGISTRAR_PKG BODY AND VERIFY STATUS
-- ============================================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- Show compilation errors, if any

SELECT
    name,
    type,
    line,
    position,
    text
FROM user_errors
WHERE name = 'REGISTRAR_PKG'
ORDER BY sequence;

-- ============================================================
-- 4. RETIRE OLD ASSIGNMENT 4 STANDALONE ROUTINES
-- ============================================================

-- Step A: List standalone routines before retirement.

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- Step B: Confirm dependencies before retirement.

SELECT
    d.name AS dependent_object,
    d.type AS dependent_type,
    d.referenced_name AS standalone_routine,
    d.referenced_type AS routine_type
FROM user_dependencies d
WHERE d.referenced_name IN (
    SELECT object_name
    FROM user_objects
    WHERE object_type IN ('FUNCTION', 'PROCEDURE')
);

-- Step C: Drop ONLY confirmed Assignment 4 routines.
-- Replace with your exact Assignment 4 routine names before running.

-- DROP PROCEDURE pr_log_action;
-- DROP PROCEDURE pr_enroll_student;
-- DROP PROCEDURE pr_record_score;
-- DROP PROCEDURE pr_recalculate_gpa;
-- DROP FUNCTION fn_can_enroll;
-- DROP FUNCTION fn_letter_grade;
-- DROP FUNCTION fn_round_score;
-- DROP FUNCTION fn_student_average;
-- DROP FUNCTION fn_seats_left;

-- Step D: Final USER_OBJECTS listing.

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN (
    'FUNCTION',
    'PROCEDURE',
    'PACKAGE',
    'PACKAGE BODY'
)
ORDER BY
    object_type,
    object_name;

-- ============================================================
-- 5. FINAL PACKAGE VALIDATION
-- ============================================================

-- Verify all four package specifications and bodies.

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;

-- Check package compilation errors.

SELECT
    name,
    type,
    line,
    position,
    text
FROM user_errors
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY name, sequence;

-- Final summary: all 4 package specifications and 4 bodies.

SELECT
    COUNT(*) AS total_objects,
    SUM(CASE WHEN status = 'VALID' THEN 1 ELSE 0 END)
        AS valid_objects,
    SUM(CASE WHEN status = 'INVALID' THEN 1 ELSE 0 END)
        AS invalid_objects
FROM user_objects
WHERE object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND object_type IN ('PACKAGE', 'PACKAGE BODY');

-- ============================================================
-- END OF PACKAGE MANAGEMENT SCRIPT
-- ============================================================
```