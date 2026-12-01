
-- ============================================================
-- AUCA REGISTRAR MODULE 2.0
-- ASSIGNMENT 5 - PHASE 5.2: PACKAGE MANAGEMENT
-- Student: Gusenga Arnold
-- Student ID: 29820
-- Course: INSY 8311
-- ============================================================

SET LINESIZE 200;
SET PAGESIZE 100;

-- ============================================================
-- STEP 1: LIST THE FOUR PACKAGES
-- Show specifications and bodies with compilation status.
-- ============================================================

PROMPT ==========================================
PROMPT STEP 1: PACKAGE OBJECTS AND STATUS
PROMPT ==========================================

SELECT object_name,
       object_type,
       status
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
-- STEP 2: COUNT SOURCE LINES
-- Show source line count for each specification and body.
-- ============================================================

PROMPT ==========================================
PROMPT STEP 2: PACKAGE SOURCE LINE COUNTS
PROMPT ==========================================

SELECT name AS package_name,
       type AS source_type,
       COUNT(*) AS source_lines
FROM user_source
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY name, type
ORDER BY name, type;

-- ============================================================
-- STEP 3: SHOW PACKAGE DEPENDENCIES
-- Identify packages depending on the constants and utility
-- packages.
-- ============================================================

PROMPT ==========================================
PROMPT STEP 3: PACKAGE DEPENDENCIES
PROMPT ==========================================

SELECT name AS dependent_package,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
AND referenced_type = 'PACKAGE'
AND name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY referenced_name, name;

-- ============================================================
-- STEP 4: RECOMPILE REGISTRAR PACKAGE BODY
-- ============================================================

PROMPT ==========================================
PROMPT STEP 4: RECOMPILE REGISTRAR_PKG BODY
PROMPT ==========================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

-- Verify compilation status.

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;

-- ============================================================
-- STEP 5: IDENTIFY OLD STANDALONE FUNCTIONS AND PROCEDURES
-- Do not drop anything until dependencies are checked.
-- ============================================================

PROMPT ==========================================
PROMPT STEP 5: OLD STANDALONE PROGRAM UNITS
PROMPT ==========================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- ============================================================
-- STEP 6: CHECK DEPENDENCIES OF OLD STANDALONE OBJECTS
-- This helps confirm that no package still uses them.
-- ============================================================

PROMPT ==========================================
PROMPT STEP 6: STANDALONE OBJECT DEPENDENCIES
PROMPT ==========================================

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name AS standalone_object,
       referenced_type
FROM user_dependencies
WHERE referenced_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY referenced_name, name;


-- ============================================================
-- STEP 7: RETIRE OLD ASSIGNMENT 4 ROUTINES
-- Drop dependent objects before the objects they use.
-- ============================================================

PROMPT ==========================================
PROMPT STEP 7: DROP OLD ASSIGNMENT 4 ROUTINES
PROMPT ==========================================

DROP PROCEDURE PR_RECALCULATE_ALL_GPAS;

DROP PROCEDURE PR_ENROLL_STUDENT;

DROP PROCEDURE PR_RECORD_SCORE;

DROP PROCEDURE PR_COURSE_REPORT;

DROP PROCEDURE PR_RECALCULATE_GPA;

DROP FUNCTION FN_CAN_ENROLL;

DROP FUNCTION FN_LETTER_GRADE;

DROP FUNCTION FN_SEATS_LEFT;

DROP FUNCTION FN_STUDENT_AVERAGE;

DROP FUNCTION FN_STUDENT_NAME;

DROP PROCEDURE PR_LOG_ACTION;

DROP PROCEDURE PR_ROUND_SCORE;

-- ============================================================
-- STEP 8: VERIFY OLD ROUTINES WERE REMOVED
-- ============================================================

PROMPT ==========================================
PROMPT STEP 8: VERIFY OLD ROUTINES
PROMPT ==========================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name IN (
    'FN_CAN_ENROLL',
    'FN_LETTER_GRADE',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_STUDENT_NAME',
    'PR_COURSE_REPORT',
    'PR_ENROLL_STUDENT',
    'PR_LOG_ACTION',
    'PR_RECALCULATE_ALL_GPAS',
    'PR_RECALCULATE_GPA',
    'PR_RECORD_SCORE',
    'PR_ROUND_SCORE'
)
ORDER BY object_type, object_name;

-- ============================================================
-- STEP 9: FINAL PACKAGE AND OBJECT LIST
-- ============================================================

PROMPT ==========================================
PROMPT STEP 9: FINAL USER OBJECTS
PROMPT ==========================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN (
    'PACKAGE',
    'PACKAGE BODY',
    'FUNCTION',
    'PROCEDURE'
)
ORDER BY object_type, object_name;
