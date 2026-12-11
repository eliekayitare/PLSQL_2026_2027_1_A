-- ============================================================
-- ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0 (Packages)
--
-- File   : 01_setup_and_baseline.sql
-- Phase  : 0 - Setup and SQL Baseline
-- Author : Mutangana Benoni | ID: 20252SEN412
--
-- Run this script first, with Run Script (F5) in SQL Developer,
-- connected as the lecturer user in the XEPDB1 database.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK ON

PROMPT ============================================================
PROMPT PHASE 0.1 - REGISTRAR_LOG AND SEQUENCES (RE-RUNNABLE)
PROMPT ============================================================

-- The script must work whether or not the Assignment 4 objects are
-- already present, so every object is created only when it is
-- missing. DDL inside PL/SQL needs EXECUTE IMMEDIATE.
DECLARE
    v_count    NUMBER;
    v_next_id  NUMBER;
BEGIN
    ---------------------------------------------------------------
    -- REGISTRAR_LOG
    ---------------------------------------------------------------
    SELECT COUNT(*)
      INTO v_count
      FROM user_tables
     WHERE table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE registrar_log (
                log_id      NUMBER PRIMARY KEY,
                action      VARCHAR2(30) NOT NULL,
                student_id  NUMBER,
                course_id   NUMBER,
                details     VARCHAR2(400),
                logged_by   VARCHAR2(30) DEFAULT USER,
                logged_at   DATE         DEFAULT SYSDATE,
                CONSTRAINT chk_registrar_log_action CHECK (
                    action IN (''ENROLL'',
                               ''ENROLL_REJECTED'',
                               ''SCORE'',
                               ''SCORE_REJECTED'',
                               ''GPA_UPDATE'')
                )
            )';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept.');
    END IF;

    ---------------------------------------------------------------
    -- REGISTRAR_LOG_SEQ
    ---------------------------------------------------------------
    SELECT COUNT(*)
      INTO v_count
      FROM user_sequences
     WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE registrar_log_seq
                START WITH 1 INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept.');
    END IF;

    ---------------------------------------------------------------
    -- ENROLLMENT_SEQ
    -- registrar_pkg needs a key for new ENROLLMENTS rows. The same
    -- "create only when missing" rule is applied, and the sequence
    -- starts above the highest existing enrollment_id so that it can
    -- never collide with the 75 rows of the lab data.
    ---------------------------------------------------------------
    SELECT COUNT(*)
      INTO v_count
      FROM user_sequences
     WHERE sequence_name = 'ENROLLMENT_SEQ';

    IF v_count = 0 THEN
        SELECT NVL(MAX(enrollment_id), 0) + 1
          INTO v_next_id
          FROM enrollments;

        EXECUTE IMMEDIATE '
            CREATE SEQUENCE enrollment_seq
                START WITH ' || v_next_id || ' INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_SEQ created, starting at ' || v_next_id || '.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_SEQ already exists - kept.');
    END IF;
END;
/

PROMPT
PROMPT --- Verification of the Phase 0.1 objects

SELECT table_name AS log_table
  FROM user_tables
 WHERE table_name = 'REGISTRAR_LOG';

SELECT sequence_name, last_number
  FROM user_sequences
 WHERE sequence_name IN ('REGISTRAR_LOG_SEQ', 'ENROLLMENT_SEQ')
 ORDER BY sequence_name;

PROMPT
PROMPT ============================================================
PROMPT PHASE 0.2 - SQL BASELINE (keep this output for the report)
PROMPT ============================================================

PROMPT
PROMPT --- Baseline A: tuition for students 1001 to 1010
PROMPT --- Students with no enrollments must show 0

SELECT s.student_id,
       s.first_name || ' ' || s.last_name                    AS full_name,
       COUNT(CASE WHEN e.status = 'Active' THEN 1 END)       AS active_enrollments,
       NVL(SUM(CASE WHEN e.status = 'Active'
                    THEN c.credits END), 0)                  AS total_credits,
       NVL(SUM(CASE WHEN e.status = 'Active'
                    THEN c.credits END), 0) * 150000         AS tuition_rwf
  FROM students s
  LEFT JOIN enrollments e
         ON e.student_id = s.student_id
  LEFT JOIN courses c
         ON c.course_id = e.course_id
 WHERE s.student_id BETWEEN 1001 AND 1010
 GROUP BY s.student_id, s.first_name, s.last_name
 ORDER BY s.student_id;

PROMPT
PROMPT --- Baseline B: grade distribution, Computer Science courses
PROMPT --- Letters are recomputed from SCORE with CASE (rule R6),
PROMPT --- not read from the stored GRADE column

SELECT c.course_code,
       c.course_name,
       COUNT(CASE WHEN e.score >= 90                     THEN 1 END) AS grade_a,
       COUNT(CASE WHEN e.score >= 80 AND e.score < 90    THEN 1 END) AS grade_b,
       COUNT(CASE WHEN e.score >= 70 AND e.score < 80    THEN 1 END) AS grade_c,
       COUNT(CASE WHEN e.score >= 60 AND e.score < 70    THEN 1 END) AS grade_d,
       COUNT(CASE WHEN e.score <  60                     THEN 1 END) AS grade_f,
       COUNT(CASE WHEN e.enrollment_id IS NOT NULL
                   AND e.score IS NULL                   THEN 1 END) AS ungraded
  FROM courses c
  LEFT JOIN enrollments e
         ON e.course_id = c.course_id
 WHERE UPPER(c.department) = 'COMPUTER SCIENCE'
 GROUP BY c.course_code, c.course_name
 ORDER BY c.course_code;

PROMPT
PROMPT --- Baseline C: the standalone objects the packages replace

SELECT object_name,
       object_type,
       status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI') AS last_ddl
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;

PROMPT
PROMPT --- Reference: the enrollment row count the test must return to

SELECT COUNT(*) AS enrollments_before_testing
  FROM enrollments;

PROMPT
PROMPT ============================================================
PROMPT 0.3 - SCHEMA CHECK
PROMPT
PROMPT The four packages are written against the standard lab
PROMPT schema. Every column listed below must report OK before the
PROMPT packages are created; a MISSING line says which package
PROMPT would fail to compile and why.
PROMPT ============================================================

DECLARE
    -- Each entry is 'TABLE.COLUMN'. A collection of strings is used
    -- because a PL/SQL record has no constructor to call here.
    TYPE t_names IS TABLE OF VARCHAR2(61);

    v_needed t_names := t_names(
        -- STUDENTS: read by reg_util_pkg, registrar_pkg, report_pkg
        'STUDENTS.STUDENT_ID',
        'STUDENTS.FIRST_NAME',
        'STUDENTS.LAST_NAME',
        'STUDENTS.GPA',
        'STUDENTS.STATUS',
        -- COURSES: read by all four packages
        'COURSES.COURSE_ID',
        'COURSES.COURSE_CODE',
        'COURSES.COURSE_NAME',
        'COURSES.CREDITS',
        'COURSES.MAX_STUDENTS',
        'COURSES.DEPARTMENT',
        'COURSES.SEMESTER',
        -- ENROLLMENTS: written by registrar_pkg, read by report_pkg
        'ENROLLMENTS.ENROLLMENT_ID',
        'ENROLLMENTS.STUDENT_ID',
        'ENROLLMENTS.COURSE_ID',
        'ENROLLMENTS.ENROLLMENT_DATE',
        'ENROLLMENTS.STATUS',
        'ENROLLMENTS.SCORE',
        'ENROLLMENTS.GRADE',
        -- REGISTRAR_LOG: written by registrar_pkg.log_action
        'REGISTRAR_LOG.LOG_ID',
        'REGISTRAR_LOG.ACTION',
        'REGISTRAR_LOG.STUDENT_ID',
        'REGISTRAR_LOG.COURSE_ID',
        'REGISTRAR_LOG.DETAILS',
        'REGISTRAR_LOG.LOGGED_BY',
        'REGISTRAR_LOG.LOGGED_AT');

    v_table   VARCHAR2(30);
    v_column  VARCHAR2(30);
    v_found   NUMBER;
    v_missing PLS_INTEGER := 0;
BEGIN
    FOR i IN 1 .. v_needed.COUNT LOOP
        v_table  := SUBSTR(v_needed(i), 1, INSTR(v_needed(i), '.') - 1);
        v_column := SUBSTR(v_needed(i), INSTR(v_needed(i), '.') + 1);

        SELECT COUNT(*)
          INTO v_found
          FROM user_tab_columns
         WHERE table_name  = v_table
           AND column_name = v_column;

        IF v_found = 0 THEN
            v_missing := v_missing + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(v_needed(i), 34) || 'MISSING');
        ELSE
            DBMS_OUTPUT.PUT_LINE(RPAD(v_needed(i), 34) || 'OK');
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------');

    IF v_missing = 0 THEN
        DBMS_OUTPUT.PUT_LINE('All ' || v_needed.COUNT ||
            ' columns present. Run 02 to 07 in order.');
    ELSE
        DBMS_OUTPUT.PUT_LINE(v_missing ||
            ' column(s) missing. The packages that read them will');
        DBMS_OUTPUT.PUT_LINE('not compile until the names are aligned.');
    END IF;
END;
/

PROMPT
PROMPT --- For the report: the full column list of the three tables

SELECT table_name, column_id, column_name, data_type, nullable
  FROM user_tab_columns
 WHERE table_name IN ('STUDENTS', 'COURSES', 'ENROLLMENTS')
 ORDER BY table_name, column_id;

PROMPT
PROMPT ============================================================
PROMPT END OF PHASE 0
PROMPT ============================================================
