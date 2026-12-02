-- =====================================================================
-- FILE    : 07_package_management.sql            (Phase 5.2)
-- Purpose : DBA script - inspect the four packages, their dependencies,
--           recompile registrar_pkg, and retire the Assignment 4
--           standalone functions and procedures.
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 1. The four packages (specification and body) and their status
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status, created, last_ddl_time
FROM   user_objects
WHERE  object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                       'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY object_name, object_type;

-- Number of source lines of each specification and body
SELECT name, type, COUNT(*) AS source_lines
FROM   user_source
WHERE  name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                'REGISTRAR_PKG', 'REPORT_PKG')
GROUP  BY name, type
ORDER  BY name, type;

-- ---------------------------------------------------------------------
-- 2. Who depends on reg_constants_pkg and reg_util_pkg
-- ---------------------------------------------------------------------
SELECT referenced_name AS used_package,
       name            AS used_by,
       type            AS used_by_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    referenced_type = 'PACKAGE'
ORDER  BY referenced_name, name, type;

-- ---------------------------------------------------------------------
-- 3. Recompile only the body of registrar_pkg and check it is VALID
-- ---------------------------------------------------------------------
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status, last_ddl_time
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- 4. Retire the Assignment 4 standalone objects
-- 4a. Proof that NONE of the four packages uses them (expect no rows)
-- ---------------------------------------------------------------------
SELECT name AS package_name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                'REGISTRAR_PKG', 'REPORT_PKG')
AND    referenced_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                           'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT',
                           'PR_LOG_ACTION', 'PR_RECALCULATE_ALL_GPAS',
                           'PR_RECALCULATE_GPA', 'PR_RECORD_SCORE',
                           'PR_ROUND_SCORE');

-- Who else (if anyone) still uses them - only other old standalone objects
SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  referenced_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                           'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT',
                           'PR_LOG_ACTION', 'PR_RECALCULATE_ALL_GPAS',
                           'PR_RECALCULATE_GPA', 'PR_RECORD_SCORE',
                           'PR_ROUND_SCORE')
AND    referenced_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY referenced_name, name;

-- ---------------------------------------------------------------------
-- 4b. DROP them. Callers first (procedures), then functions.
-- Each drop is skipped safely if the object is already gone, and refused
-- if one of the packages depends on it, so the script never fails.
-- ---------------------------------------------------------------------
DECLARE
    TYPE t_names IS TABLE OF VARCHAR2(128);
    v_old t_names := t_names(
        'PR_RECALCULATE_ALL_GPAS', 'PR_RECALCULATE_GPA', 'PR_ENROLL_STUDENT',
        'PR_RECORD_SCORE', 'PR_COURSE_REPORT', 'PR_ROUND_SCORE', 'PR_LOG_ACTION',
        'FN_CAN_ENROLL', 'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
        'FN_SEATS_LEFT', 'FN_LETTER_GRADE');
    v_type  user_objects.object_type%TYPE;
    v_users PLS_INTEGER;
BEGIN
    FOR i IN 1 .. v_old.COUNT LOOP
        BEGIN
            SELECT object_type INTO v_type
            FROM   user_objects
            WHERE  object_name = v_old(i)
            AND    object_type IN ('FUNCTION', 'PROCEDURE');

            SELECT COUNT(*) INTO v_users
            FROM   user_dependencies
            WHERE  referenced_name = v_old(i)
            AND    type IN ('PACKAGE', 'PACKAGE BODY');

            IF v_users > 0 THEN
                DBMS_OUTPUT.PUT_LINE('KEPT    ' || v_old(i)
                                     || ' - still used by a package');
            ELSE
                EXECUTE IMMEDIATE 'DROP ' || v_type || ' ' || v_old(i);
                DBMS_OUTPUT.PUT_LINE('DROPPED ' || RPAD(v_type, 10) || v_old(i));
            END IF;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('SKIPPED ' || v_old(i) || ' - does not exist');
        END;
    END LOOP;
END;
/

-- ---------------------------------------------------------------------
-- 4c. Objects after the clean-up: only the packages remain (all VALID)
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;
