-- ============================================================
-- AUCA - INSY 8311 Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
--
-- File   : 07_package_management.sql
-- Phase  : 5.2 - Package management for the DBA
-- Author : Mutangana Benoni | ID: 20252SEN412
--
-- This script inspects the four packages, shows who depends on
-- whom, recompiles one body, and then retires the standalone
-- Assignment 4 objects - but only after proving that no package
-- still uses them.
--
-- Run 06_integration_test.sql first, so that its ROLLBACK has
-- already put the data back.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220
SET PAGESIZE 200
SET VERIFY OFF

PROMPT ============================================================
PROMPT 1. THE FOUR PACKAGES: STATUS AND SIZE
PROMPT ============================================================

SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
          FROM user_source s
         WHERE s.name = o.object_name
           AND s.type = o.object_type) AS source_lines,
       TO_CHAR(o.created,       'YYYY-MM-DD HH24:MI') AS created,
       TO_CHAR(o.last_ddl_time, 'YYYY-MM-DD HH24:MI') AS last_ddl
  FROM user_objects o
 WHERE o.object_name IN ('REG_CONSTANTS_PKG',
                         'REG_UTIL_PKG',
                         'REGISTRAR_PKG',
                         'REPORT_PKG')
   AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
 ORDER BY CASE o.object_name
              WHEN 'REG_CONSTANTS_PKG' THEN 1
              WHEN 'REG_UTIL_PKG'      THEN 2
              WHEN 'REGISTRAR_PKG'     THEN 3
              ELSE 4
          END,
          o.object_type;

PROMPT
PROMPT --- Any package that is not VALID (this list must be empty)

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
   AND status <> 'VALID'
 ORDER BY object_name, object_type;

PROMPT
PROMPT --- reg_constants_pkg has a specification and NO body

SELECT object_type, COUNT(*) AS how_many
  FROM user_objects
 WHERE object_name = 'REG_CONSTANTS_PKG'
 GROUP BY object_type
 ORDER BY object_type;

PROMPT
PROMPT ============================================================
PROMPT 2. DEPENDENCIES
PROMPT ============================================================

PROMPT
PROMPT --- Who depends on reg_constants_pkg and reg_util_pkg

SELECT d.referenced_name AS depends_on,
       d.name            AS dependent_object,
       d.type            AS dependent_type
  FROM user_dependencies d
 WHERE d.referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
   AND d.referenced_type IN ('PACKAGE', 'PACKAGE BODY')
 ORDER BY d.referenced_name, d.name, d.type;

PROMPT
PROMPT --- The same information the other way round: what each of
PROMPT --- the four packages needs in order to compile

SELECT d.name       AS package_part,
       d.type       AS part_type,
       d.referenced_name,
       d.referenced_type
  FROM user_dependencies d
 WHERE d.name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                  'REGISTRAR_PKG', 'REPORT_PKG')
   AND d.referenced_owner = USER
 ORDER BY d.name, d.type, d.referenced_name;

PROMPT
PROMPT ============================================================
PROMPT 3. RECOMPILE registrar_pkg AND SHOW IT IS STILL VALID
PROMPT ============================================================

PROMPT
PROMPT --- Status before the recompilation

SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS last_ddl
  FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG'
 ORDER BY object_type;

ALTER PACKAGE registrar_pkg COMPILE BODY;

SHOW ERRORS PACKAGE BODY registrar_pkg

PROMPT
PROMPT --- Status after the recompilation (both parts must be VALID)

SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS last_ddl
  FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG'
 ORDER BY object_type;

PROMPT
PROMPT --- Recompiling the body also reset the session state, so the
PROMPT --- initialization section runs again on the next call.

BEGIN
    registrar_pkg.print_session_summary;
END;
/

PROMPT
PROMPT ============================================================
PROMPT 4. RETIRE THE STANDALONE ASSIGNMENT 4 OBJECTS
PROMPT ============================================================

PROMPT
PROMPT --- 4a. The objects that are candidates for removal

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;

PROMPT
PROMPT --- 4b. Proof that no package still uses any of them.
PROMPT --- Every standalone object must report NOT USED BY ANY
PROMPT --- PACKAGE before it may be dropped.

SELECT o.object_name,
       o.object_type,
       NVL((SELECT LISTAGG(d.name || ' (' || d.type || ')', ', ')
                       WITHIN GROUP (ORDER BY d.name, d.type)
              FROM user_dependencies d
             WHERE d.referenced_name = o.object_name
               AND d.referenced_type = o.object_type
               AND d.type IN ('PACKAGE', 'PACKAGE BODY')),
           'NOT USED BY ANY PACKAGE') AS used_by_packages
  FROM user_objects o
 WHERE o.object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY o.object_type, o.object_name;

PROMPT
PROMPT --- 4c. Every dependency on those objects, from any object
PROMPT --- type (empty output means nothing at all refers to them)

SELECT d.referenced_name AS old_object,
       d.referenced_type AS old_type,
       d.name            AS still_used_by,
       d.type            AS user_type
  FROM user_dependencies d
 WHERE d.referenced_owner = USER
   AND d.referenced_type IN ('FUNCTION', 'PROCEDURE')
   AND d.name <> d.referenced_name
 ORDER BY d.referenced_name, d.name;

PROMPT
PROMPT --- 4d. Drop them. An object that a package still needs is
PROMPT --- skipped, not dropped, and reported instead.

DECLARE
    -- The Assignment 4 interface, in one list.
    TYPE t_names IS TABLE OF VARCHAR2(30);

    v_old t_names := t_names(
        'FN_LETTER_GRADE',
        'FN_STUDENT_NAME',
        'FN_SEATS_LEFT',
        'FN_STUDENT_AVERAGE',
        'FN_CAN_ENROLL',
        'PR_LOG_ACTION',
        'PR_ROUND_SCORE',
        'PR_ENROLL_STUDENT',
        'PR_RECORD_SCORE',
        'PR_RECALCULATE_GPA',
        'PR_RECALCULATE_ALL_GPAS',
        'PR_COURSE_REPORT');

    v_type    user_objects.object_type%TYPE;
    v_used_by NUMBER;
    v_dropped PLS_INTEGER := 0;
    v_skipped PLS_INTEGER := 0;
    v_absent  PLS_INTEGER := 0;
BEGIN
    FOR i IN 1 .. v_old.COUNT LOOP

        -- Does the object still exist?
        BEGIN
            SELECT object_type
              INTO v_type
              FROM user_objects
             WHERE object_name = v_old(i)
               AND object_type IN ('FUNCTION', 'PROCEDURE');
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_absent := v_absent + 1;
                DBMS_OUTPUT.PUT_LINE(RPAD(v_old(i), 26) ||
                                     'not present - nothing to drop');
                CONTINUE;
        END;

        -- Is anything still depending on it?
        SELECT COUNT(*)
          INTO v_used_by
          FROM user_dependencies
         WHERE referenced_name  = v_old(i)
           AND referenced_owner = USER
           AND name <> v_old(i);

        IF v_used_by > 0 THEN
            v_skipped := v_skipped + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(v_old(i), 26) ||
                'KEPT - ' || v_used_by ||
                ' object(s) still depend on it');
        ELSE
            EXECUTE IMMEDIATE 'DROP ' || v_type || ' ' || v_old(i);
            v_dropped := v_dropped + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(v_old(i), 26) ||
                'dropped (' || LOWER(v_type) || ')');
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dropped: ' || v_dropped ||
                         '   Kept: ' || v_skipped ||
                         '   Already absent: ' || v_absent);
END;
/

PROMPT
PROMPT --- 4e. USER_OBJECTS after the clean-up. No FUNCTION or
PROMPT --- PROCEDURE of the old module should remain, and the four
PROMPT --- packages must still be VALID.

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE',
                       'PACKAGE', 'PACKAGE BODY')
 ORDER BY object_type, object_name;

PROMPT
PROMPT --- 4f. The module still works after the old objects are gone

DECLARE
    v_msg VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('Smoke test: ' || v_msg);
    DBMS_OUTPUT.PUT_LINE('Tuition 1001: ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)));
    ROLLBACK;                       -- the caller undoes the smoke test
    DBMS_OUTPUT.PUT_LINE('Smoke test rolled back.');
END;
/

SELECT COUNT(*) AS enrollments_after_smoke_test FROM enrollments;

PROMPT
PROMPT ============================================================
PROMPT END OF PHASE 5.2
PROMPT ============================================================
