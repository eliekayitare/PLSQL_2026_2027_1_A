
-- ===========================================
-- SECTION 1: PACKAGE INVENTORY
-- Author : Mutangana Joseph | ID: 29061
-- Purpose: List package specifications and bodies,
--          their status and source line counts.
-- ===========================================

SELECT
    o.OBJECT_NAME,
    o.OBJECT_TYPE,
    o.STATUS,
    COUNT(s.LINE) AS SOURCE_LINES
FROM USER_OBJECTS o
LEFT JOIN USER_SOURCE s
    ON o.OBJECT_NAME = s.NAME
    AND o.OBJECT_TYPE = s.TYPE
WHERE o.OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
  AND o.OBJECT_NAME IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
GROUP BY
    o.OBJECT_NAME,
    o.OBJECT_TYPE,
    o.STATUS
ORDER BY
    o.OBJECT_NAME,
    o.OBJECT_TYPE;


-- ===========================================
-- SECTION 2: PACKAGE DEPENDENCIES
-- Purpose: Display dependencies between packages.
-- ===========================================

SELECT
    NAME AS PACKAGE_NAME,
    REFERENCED_NAME AS DEPENDS_ON,
    REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE TYPE IN ('PACKAGE', 'PACKAGE BODY')
  AND REFERENCED_NAME IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG'
  )
ORDER BY NAME, REFERENCED_NAME;



-- ===========================================
-- SECTION 3: RECOMPILE PACKAGE BODY
-- Purpose: Recompile REGISTRAR_PKG body and
--          verify its compilation status.
-- ===========================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG'
ORDER BY OBJECT_TYPE;



-- ===========================================
-- SECTION 4: CHECK OLD ROUTINE DEPENDENCIES
-- Purpose: Ensure no package depends on the
--          old standalone Registrar routines.
-- ===========================================

SELECT
    NAME AS PACKAGE_NAME,
    TYPE AS OBJECT_TYPE,
    REFERENCED_NAME AS OLD_ROUTINE
FROM USER_DEPENDENCIES
WHERE TYPE IN ('PACKAGE', 'PACKAGE BODY')
  AND REFERENCED_TYPE IN ('FUNCTION', 'PROCEDURE')
  AND REFERENCED_NAME IN (
      'FN_CAN_ENROLL',
      'FN_LETTER_GRADE',
      'FN_SEATS_LEFT',
      'FN_STUDENT_AVERAGE',
      'FN_STUDENT_NAME',
      'PR_COURSE_REPORT',
      'PR_ENROLL_STUDENT',
      'PR_LOG_ACTION',
      'PR_RECALCULATE_GPA',
      'PR_RECORD_SCORE',
      'PR_ROUND_SCORE'
  )
ORDER BY NAME, REFERENCED_NAME;


-- ===========================================
-- SECTION 5: DROP OLD STANDALONE ROUTINES
-- Purpose: Retire old Assignment 4 routines
--          after checking package dependencies.
-- ===========================================

DROP FUNCTION fn_can_enroll;
DROP FUNCTION fn_letter_grade;
DROP FUNCTION fn_seats_left;
DROP FUNCTION fn_student_average;
DROP FUNCTION fn_student_name;

DROP PROCEDURE pr_course_report;
DROP PROCEDURE pr_enroll_student;
DROP PROCEDURE pr_log_action;
DROP PROCEDURE pr_recalculate_gpa;
DROP PROCEDURE pr_record_score;
DROP PROCEDURE pr_round_score;
