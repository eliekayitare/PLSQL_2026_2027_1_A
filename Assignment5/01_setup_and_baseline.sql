-- =========================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- Course: INSY 8311 - Database Development with PL/SQL
-- Student: Arnold Gusenga
-- Student ID: 29820
-- Branch: 29820_arnold_gusenga_assignment5
--
-- FILE: 01_setup_and_baseline.sql
-- PURPOSE:
-- Phase 0: Setup and SQL Baseline
-- =========================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100
    -- =========================================================
    -- PHASE 0: SETUP AND SQL BASELINE
    -- =========================================================
    -- =========================================================
    -- PHASE 0.1: CREATE REGISTRAR_LOG IF IT DOES NOT EXIST
    -- =========================================================


DECLARE v_count NUMBER;

BEGIN
SELECT
    COUNT(*) INTO v_count
FROM
    USER_TABLES
WHERE
    TABLE_NAME = 'REGISTRAR_LOG';

IF v_count = 0 THEN EXECUTE IMMEDIATE '
            CREATE TABLE registrar_log (
                log_id NUMBER PRIMARY KEY,
                action VARCHAR2(30) NOT NULL,
                student_id NUMBER,
                course_id NUMBER,
                details VARCHAR2(400),
                logged_by VARCHAR2(128) DEFAULT USER,
                logged_at DATE DEFAULT SYSDATE,

                CONSTRAINT chk_registrar_log_action
                CHECK (
                    action IN (
                        ''ENROLL'',
                        ''ENROLL_REJECTED'',
                        ''SCORE'',
                        ''SCORE_REJECTED'',
                        ''GPA_UPDATE''
                    )
                )
            )';

DBMS_OUTPUT.PUT_LINE ('REGISTRAR_LOG table created.');

ELSE DBMS_OUTPUT.PUT_LINE ('REGISTRAR_LOG already exists.');

END IF;

END;

/
-- =========================================================
-- PHASE 0.1: CREATE REGISTRAR_LOG_SEQ IF IT DOES NOT EXIST
-- =========================================================
DECLARE v_count NUMBER;

BEGIN
SELECT
    COUNT(*) INTO v_count
FROM
    USER_SEQUENCES
WHERE
    SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

IF v_count = 0 THEN EXECUTE IMMEDIATE '
            CREATE SEQUENCE registrar_log_seq
            START WITH 1
            INCREMENT BY 1
            NOCACHE';

DBMS_OUTPUT.PUT_LINE ('REGISTRAR_LOG_SEQ created.');

ELSE DBMS_OUTPUT.PUT_LINE ('REGISTRAR_LOG_SEQ already exists.');

END IF;

END;

/
-- =========================================================
-- VERIFY PHASE 0.1
-- =========================================================
SELECT
    TABLE_NAME
FROM
    USER_TABLES
WHERE
    TABLE_NAME = 'REGISTRAR_LOG';

SELECT
    SEQUENCE_NAME
FROM
    USER_SEQUENCES
WHERE
    SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

-- =========================================================
-- PHASE 0.2 (QUERY 1): TUITION BASELINE
-- Students 1001 to 1010
-- Rule R10: Tuition = Active enrollment credits * 150,000
-- =========================================================

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,

    COUNT(e.enrollment_id) AS active_enrollments,

    NVL(SUM(c.credits), 0) AS total_credits,

    NVL(SUM(c.credits), 0) * 150000 AS tuition

FROM students s

LEFT JOIN enrollments e
    ON s.student_id = e.student_id
    AND e.status = 'Active'

LEFT JOIN courses c
    ON e.course_id = c.course_id

WHERE s.student_id BETWEEN 1001 AND 1010

GROUP BY
    s.student_id,
    s.first_name,
    s.last_name

ORDER BY s.student_id;

-- =========================================================
-- PHASE 0.2 (QUERY 2): COMPUTER SCIENCE GRADE DISTRIBUTION
-- Rule R6: Calculate grades using SCORE and CASE
-- =========================================================

SELECT
    c.course_code,
    c.course_name,

    COUNT(CASE
        WHEN e.score >= 90 THEN 1
    END) AS grade_A,

    COUNT(CASE
        WHEN e.score >= 80 AND e.score < 90 THEN 1
    END) AS grade_B,

    COUNT(CASE
        WHEN e.score >= 70 AND e.score < 80 THEN 1
    END) AS grade_C,

    COUNT(CASE
        WHEN e.score >= 60 AND e.score < 70 THEN 1
    END) AS grade_D,

    COUNT(CASE
        WHEN e.score < 60 THEN 1
    END) AS grade_F,

    COUNT(CASE
        WHEN e.score IS NULL THEN 1
    END) AS ungraded

FROM courses c

LEFT JOIN enrollments e
    ON c.course_id = e.course_id

WHERE c.department = 'Computer Science'

GROUP BY
    c.course_code,
    c.course_name

ORDER BY c.course_code;

-- =========================================================
-- PHASE 0.2 (QUERY 3): CURRENT STANDALONE OBJECTS
-- Identify objects that packages will replace
-- =========================================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;