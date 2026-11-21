
-- 1: phase5 script of database administrator
-- Purpose: List package specifications and bodies,
--          their status and source line counts.
--Author:Gashemeza James | 20252SEN062
-- ===========================================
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


--  2: PACKAGE DEPENDENCIES


SELECT
    name AS package_name,
    referenced_name AS depends_on
FROM user_dependencies
WHERE type = 'PACKAGE BODY'
  AND referenced_type = 'PACKAGE'
  AND referenced_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG'
  )
ORDER BY name, referenced_name;



--  3:  TO RECOMPILE PACKAGE BODY
-- Purpose: Recompile REGISTRAR_PKG body and
--          verify its compilation status.
--==========================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;



-- SECTION 4:
-----Stand alone ASSIgnment4
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;


--====USER DEENDENCIES with no package--====

SELECT
    name AS package_name,
    type AS object_type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND referenced_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY name, referenced_name;


--  drop old standalone routine
----Procedure
---============================
DROP PROCEDURE PR_ENROLL_STUDENT;
DROP PROCEDURE PR_COURSE_REPORT;
DROP PROCEDURE PR_RECORD_SCORE;
DROP PROCEDURE PR_RECALCULATE_ALL_GPA;
DROP PROCEDURE PR_RECALCULATE_ALL_GPAS;

--drop Functions--

DROP FUNCTION FN_CAN_ENROLL;
DROP FUNCTION FN_LETTER_GRADE;
DROP FUNCTION FN_SEATS_LEFT;
DROP FUNCTION FN_STUDENT_AVERAGE;
DROP FUNCTION FN_STUDENT_NAME;
DROP PROCEDURE PR_LOG_ACTION;
DROP PROCEDURE PR_ROUND_SCORE;

----List of User_object Again

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;