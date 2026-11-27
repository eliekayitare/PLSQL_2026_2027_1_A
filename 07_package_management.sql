/*
SCRIPT  : 07_package_management.sql
Purpose : Phase 5.2 - DBA package inspection, dependencies, recompilation, and cleanup
Author  : Eric Kayihura  ID: 29719
*/
SET SERVEROUTPUT ON;

-- 1. List all four packages (spec and body) with status and source line counts
SELECT o.object_name,
       o.object_type,
       o.status,
       COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
       ON o.object_name = s.name
      AND o.object_type = s.type
WHERE o.object_name IN (
    'REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG'
)
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

-- 2. Show which packages depend on REG_CONSTANTS_PKG and REG_UTIL_PKG
SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY referenced_name, name;

-- 3. Recompile registrar_pkg body and verify VALID status
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- 4. Verify no package depends on old standalone Assignment 4 routines
SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
    'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
    'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'
);

-- 5. Safely drop old standalone Assignment 4 functions and procedures
DECLARE
    TYPE t_obj_tab IS TABLE OF VARCHAR2(100);
    v_objs t_obj_tab := t_obj_tab(
        'FUNCTION FN_LETTER_GRADE',
        'FUNCTION FN_STUDENT_NAME',
        'FUNCTION FN_SEATS_LEFT',
        'FUNCTION FN_STUDENT_AVERAGE',
        'FUNCTION FN_CAN_ENROLL',
        'PROCEDURE PR_LOG_ACTION',
        'PROCEDURE PR_ROUND_SCORE',
        'PROCEDURE PR_ENROLL_STUDENT',
        'PROCEDURE PR_RECORD_SCORE',
        'PROCEDURE PR_RECALCULATE_GPA',
        'PROCEDURE PR_RECALCULATE_ALL_GPAS',
        'PROCEDURE PR_COURSE_REPORT'
    );
BEGIN
    FOR i IN 1 .. v_objs.COUNT LOOP
        BEGIN
            EXECUTE IMMEDIATE 'DROP ' || v_objs(i);
            DBMS_OUTPUT.PUT_LINE('Dropped ' || v_objs(i));
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('Skipped ' || v_objs(i) || ' (not present)');
        END;
    END LOOP;
END;
/

-- 6. Final USER_OBJECTS listing confirming only packages remain
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;