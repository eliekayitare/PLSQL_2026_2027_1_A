
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

PROMPT =====================================================
PROMPT PHASE 5 - PACKAGE MANAGEMENT
PROMPT =====================================================

PROMPT
PROMPT 1. PACKAGE OBJECT STATUS
PROMPT =====================================================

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

PROMPT
PROMPT 2. PACKAGE SOURCE LINE COUNTS
PROMPT =====================================================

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

PROMPT
PROMPT 3. PACKAGE DEPENDENCIES
PROMPT =====================================================

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY referenced_name, name, type;

PROMPT
PROMPT 4. RECOMPILE REGISTRAR PACKAGE BODY
PROMPT =====================================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

PROMPT
PROMPT 5. VERIFY REGISTRAR PACKAGE AFTER RECOMPILATION
PROMPT =====================================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
  AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;

PROMPT
PROMPT 6. CHECK DEPENDENCIES ON OLD STANDALONE ROUTINES
PROMPT =====================================================

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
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
ORDER BY referenced_name, name, type;

PROMPT
PROMPT 7. LIST EXISTING STANDALONE ROUTINES
PROMPT =====================================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
  AND object_name IN (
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

PROMPT
PROMPT PHASE 5 CHECKS COMPLETED.
PROMPT Review the dependency results before dropping old routines.
PROMPT =====================================================


PROMPT
PROMPT =====================================================
PROMPT 8. RETIRE OLD STANDALONE ASSIGNMENT 4 ROUTINES
PROMPT =====================================================

-- Drop dependent routines before the routines they use.

DROP PROCEDURE PR_ENROLL_STUDENT;
DROP PROCEDURE PR_RECORD_SCORE;
DROP PROCEDURE PR_COURSE_REPORT;
DROP PROCEDURE PR_RECALCULATE_ALL_GPAS;
DROP PROCEDURE PR_RECALCULATE_GPA;

DROP FUNCTION FN_CAN_ENROLL;
DROP FUNCTION FN_LETTER_GRADE;
DROP FUNCTION FN_STUDENT_AVERAGE;
DROP PROCEDURE PR_LOG_ACTION;
DROP PROCEDURE PR_ROUND_SCORE;
DROP FUNCTION FN_SEATS_LEFT;
DROP FUNCTION FN_STUDENT_NAME;

PROMPT
PROMPT 9. VERIFY OLD STANDALONE ROUTINES WERE REMOVED
PROMPT =====================================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
  AND object_name IN (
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

PROMPT
PROMPT 10. FINAL PACKAGE OBJECT STATUS
PROMPT =====================================================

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

PROMPT
PROMPT PACKAGE MANAGEMENT COMPLETED.
PROMPT =====================================================
