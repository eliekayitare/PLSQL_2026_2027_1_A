-- ===========================================
-- FILE    : 01_setup_and_baseline.sql
-- Phase 0 : Setup and SQL Baseline
-- Student : Melissa | ID: 28478
-- ===========================================
-- Creates REGISTRAR_LOG and REGISTRAR_LOG_SEQ
-- if they do not already exist, then runs three
-- baseline SQL queries.
-- ===========================================

SET SERVEROUTPUT ON


-- ===========================================
-- 0.1  REGISTRAR_LOG table and sequence
-- Student: Melissa | ID: 28478
-- ===========================================
-- Creates the table only when it is missing so
-- the script is safe to run on a database that
-- already has Assignment 4 objects.

DECLARE
    v_count NUMBER;
BEGIN
    -- Create table if it does not exist
    SELECT COUNT(*) INTO v_count
      FROM user_tables WHERE table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE registrar_log (
                log_id      NUMBER         PRIMARY KEY,
                action      VARCHAR2(30)   NOT NULL,
                student_id  NUMBER,
                course_id   NUMBER,
                details     VARCHAR2(400),
                logged_by   VARCHAR2(30)   DEFAULT USER,
                logged_at   DATE           DEFAULT SYSDATE,
                CONSTRAINT chk_reg_log_action
                    CHECK (action IN (''ENROLL'',''ENROLL_REJECTED'',
                                      ''SCORE'',''SCORE_REJECTED'',''GPA_UPDATE''))
            )';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept as is.');
    END IF;

    -- Create sequence if it does not exist
    SELECT COUNT(*) INTO v_count
      FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept as is.');
    END IF;
END;
/


-- ===========================================
-- 0.2(a)  Tuition Baseline
-- Student: Melissa | ID: 28478
-- ===========================================
-- For students 1001-1010: full name, number of
-- Active enrollments, total credits and tuition
-- (total credits * 150,000). Students with no
-- enrollments still appear showing 0.

PROMPT === 0.2(a) Tuition Baseline ===

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name          AS full_name,
    COUNT(e.enrollment_id)                       AS active_enrollments,
    NVL(SUM(c.credits), 0)                       AS total_credits,
    NVL(SUM(c.credits), 0) * 150000              AS tuition_rwf
FROM students s
    LEFT JOIN enrollments e
        ON  e.student_id = s.student_id
        AND e.status     = 'Active'
    LEFT JOIN courses c
        ON  c.course_id  = e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;


-- ===========================================
-- 0.2(b)  Grade Distribution Baseline
-- Student: Melissa | ID: 28478
-- ===========================================
-- For every Computer Science course: course code
-- and the count of A/B/C/D/F grades calculated
-- from the score using a CASE (R6), plus the
-- number of ungraded enrollments.

PROMPT === 0.2(b) Grade Distribution (Computer Science) ===

SELECT
    c.course_code,
    SUM(CASE WHEN e.score >= 90              THEN 1 ELSE 0 END) AS grade_a,
    SUM(CASE WHEN e.score >= 80
              AND e.score <  90              THEN 1 ELSE 0 END) AS grade_b,
    SUM(CASE WHEN e.score >= 70
              AND e.score <  80              THEN 1 ELSE 0 END) AS grade_c,
    SUM(CASE WHEN e.score >= 60
              AND e.score <  70              THEN 1 ELSE 0 END) AS grade_d,
    SUM(CASE WHEN e.score IS NOT NULL
              AND e.score <  60              THEN 1 ELSE 0 END) AS grade_f,
    SUM(CASE WHEN e.score IS NULL            THEN 1 ELSE 0 END) AS ungraded
FROM courses c
    JOIN enrollments e ON e.course_id = c.course_id
WHERE c.department = 'Computer Science'
GROUP BY c.course_code
ORDER BY c.course_code;


-- ===========================================
-- 0.2(c)  Current Objects Baseline
-- Student: Melissa | ID: 28478
-- ===========================================
-- Lists every standalone FUNCTION and PROCEDURE
-- in the schema. These are the objects that the
-- packages will replace.

PROMPT === 0.2(c) Current Standalone Objects ===

SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'DD-MON-YYYY') AS last_compiled
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;
