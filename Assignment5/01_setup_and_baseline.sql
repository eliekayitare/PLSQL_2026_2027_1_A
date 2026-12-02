-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5 (Project): Registrar Module 2.0 - Packages
-- Phase 0: Setup and SQL Baseline (10 pts)
-- Script : 01_setup_and_baseline.sql
-- Run as : HUSSINA (XEPDB1)
-- Author : Umutoni Hussina | ID: 28222
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ============================================================
-- 0.1 REGISTRAR_LOG table and sequence
-- ============================================================
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM user_tables
    WHERE table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE registrar_log (
                log_id NUMBER PRIMARY KEY,
                action VARCHAR2(30) NOT NULL,
                student_id NUMBER,
                course_id NUMBER,
                details VARCHAR2(400),
                logged_by VARCHAR2(30) DEFAULT USER,
                logged_at DATE DEFAULT SYSDATE,
                CONSTRAINT chk_registrar_log_action CHECK
                (action IN ('ENROLL','ENROLL_REJECTED','SCORE',
                            'SCORE_REJECTED','GPA_UPDATE'))
            )
        ]';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists; retained.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM user_sequences
    WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists; retained.');
    END IF;
END;
/

-- Confirm the log table and sequence.
DESC registrar_log;

SELECT sequence_name, last_number
FROM user_sequences
WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

SELECT COUNT(*) AS log_rows_now
FROM registrar_log;

-- ============================================================
-- 0.2 SQL baseline: tuition for students 1001-1010
-- R10: tuition = active credits * RWF 150,000.
-- ============================================================
COLUMN full_name FORMAT A25
COLUMN course_code FORMAT A12
COLUMN object_name FORMAT A30
COLUMN object_type FORMAT A15
COLUMN status FORMAT A10

SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(c.course_id) AS active_enrollments,
       NVL(SUM(c.credits), 0) AS total_credits,
       NVL(SUM(c.credits), 0) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN enrollments e
       ON e.student_id = s.student_id
      AND UPPER(e.status) = 'ACTIVE'
LEFT JOIN courses c
       ON c.course_id = e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

-- ============================================================
-- Baseline 2: grade distribution for Computer Science courses.
-- ============================================================
SELECT c.course_code,
       COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS a_count,
       COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS b_count,
       COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS c_count,
       COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS d_count,
       COUNT(CASE WHEN e.score < 60 THEN 1 END) AS f_count,
       COUNT(CASE WHEN e.enrollment_id IS NOT NULL
                       AND e.score IS NULL THEN 1 END) AS ungraded
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
WHERE c.department = 'Computer Science'
GROUP BY c.course_id, c.course_code
ORDER BY c.course_code;

-- ============================================================
-- Baseline 3: existing standalone functions and procedures.
-- ============================================================
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;
