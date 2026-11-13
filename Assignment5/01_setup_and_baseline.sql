-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5 (Project): Registrar Module 2.0 - Packages
-- Phase 0 : Setup and SQL Baseline (10 pts)
-- Script  : 01_setup_and_baseline.sql
-- Run as  : lecturer (XEPDB1)
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ============================================================
-- 0.1  Log table REGISTRAR_LOG and its sequence
--      Works in both cases: if the objects already exist (from
--      Assignment 4) they are kept with their rows; if they are
--      missing they are created. USER_TABLES / USER_SEQUENCES
--      are checked first and EXECUTE IMMEDIATE creates only what
--      is missing.
--      Rule applied: R8 (every action is logged)
-- ============================================================
DECLARE
    v_count NUMBER;
BEGIN
    -- the table
    SELECT COUNT(*)
    INTO   v_count
    FROM   user_tables
    WHERE  table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE TABLE registrar_log (
                 log_id NUMBER PRIMARY KEY,
                 action VARCHAR2(30) NOT NULL,
                 student_id NUMBER,
                 course_id NUMBER,
                 details VARCHAR2(400),
                 logged_by VARCHAR2(30) DEFAULT USER,
                 logged_at   DATE DEFAULT SYSDATE,
                 CONSTRAINT chk_registrar_log_action
                 CHECK (action IN (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE''))
             )';
        DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG was missing: created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG already exists: kept.');
    END IF;

    -- the sequence
    SELECT COUNT(*)
    INTO   v_count
    FROM   user_sequences
    WHERE  sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('Sequence REGISTRAR_LOG_SEQ was missing: created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Sequence REGISTRAR_LOG_SEQ already exists: kept.');
    END IF;
END;
/

-- Structure of the log table and its current number of rows
DESC registrar_log;

SELECT COUNT(*) AS log_rows_now
FROM   registrar_log;


-- ============================================================
-- 0.2  SQL baseline (snapshot BEFORE the packages exist).
--      Plain SQL only: the packages will be compared with these
--      results later.
-- ============================================================

COLUMN full_name        FORMAT A20
COLUMN course_code      FORMAT A11
COLUMN object_name      FORMAT A30
COLUMN object_type      FORMAT A12
COLUMN status           FORMAT A8

-- ------------------------------------------------------------
-- Baseline 1: Tuition for students 1001 to 1010 (rule R10)
-- Full name, number of Active enrollments, total credits and
-- tuition = credits * 150,000. A LEFT JOIN keeps students who
-- have no enrollments (they show 0). The 'Active' filter is in
-- the ON clause so it does not remove those students.
-- ------------------------------------------------------------
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(c.course_id) AS active_enrollments,
       NVL(SUM(c.credits), 0) AS total_credits,
       NVL(SUM(c.credits), 0) * 150000 AS tuition_rwf
FROM   students s
LEFT JOIN enrollments e
       ON  e.student_id = s.student_id
       AND e.status     = 'Active'
LEFT JOIN courses c
       ON  c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

-- ------------------------------------------------------------
-- Baseline 2: Grade distribution of the Computer Science courses
-- The letters are calculated from the SCORE with CASE (rule R6),
-- NOT taken from the stored grade column. Ungraded enrollments
-- (score IS NULL) are counted separately. COUNT ignores the NULL
-- that CASE gives when the condition is false.
-- ------------------------------------------------------------
SELECT c.course_code,
       COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS a_count,
       COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS b_count,
       COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS c_count,
       COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS d_count,
       COUNT(CASE WHEN e.score <  60 THEN 1 END) AS f_count,
       COUNT(CASE WHEN e.enrollment_id IS NOT NULL AND e.score IS NULL   THEN 1 END) AS ungraded
FROM   courses c
LEFT JOIN enrollments e
       ON  e.course_id = c.course_id
WHERE  c.department = 'Computer Science'
GROUP BY c.course_id, c.course_code
ORDER BY c.course_code;

-- ------------------------------------------------------------
-- Baseline 3: Current objects
-- Every FUNCTION and PROCEDURE in my schema with its status.
-- These are the objects that the packages will replace.
-- (Procedures of older assignments may be INVALID: that is
-- expected and not related to this project.)
-- ------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;
