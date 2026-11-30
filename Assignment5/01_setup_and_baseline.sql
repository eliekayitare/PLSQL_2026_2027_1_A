-- ============================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
-- PHASE 0: SETUP AND BASELINE
--
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- Schema: DESIREE
-- PDB: XEPDB1
--
-- Purpose:
-- 1. Verify database connection.
-- 2. Ensure REGISTRAR_LOG table exists.
-- 3. Ensure REGISTRAR_LOG_SEQ sequence exists.
-- 4. Display baseline table counts.
-- 5. Display tuition for students 1001-1010.
-- 6. Display Computer Science grade distribution.
-- 7. Display current database objects.
--
-- IMPORTANT:
-- Existing REGISTRAR_LOG objects are preserved.
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 1. CONNECTION AND CONTAINER CHECK
-- ============================================================

PROMPT
PROMPT ==================================================
PROMPT PHASE 0 - CONNECTION AND REQUIRED OBJECT CHECK
PROMPT ==================================================

SELECT
    USER AS connected_user,
    SYS_CONTEXT('USERENV', 'CON_NAME') AS container_name
FROM dual;

-- ============================================================
-- 2. CREATE REGISTRAR_LOG ONLY IF IT DOES NOT EXIST
-- ============================================================

DECLARE
    v_table_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_table_count
    FROM user_tables
    WHERE table_name = 'REGISTRAR_LOG';

    IF v_table_count = 0 THEN

        EXECUTE IMMEDIATE '
            CREATE TABLE registrar_log (
                log_id      NUMBER PRIMARY KEY,
                action      VARCHAR2(30) NOT NULL,
                student_id  NUMBER,
                course_id   NUMBER,
                details     VARCHAR2(400),
                logged_by   VARCHAR2(30) DEFAULT USER,
                logged_at   DATE DEFAULT SYSDATE,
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

        DBMS_OUTPUT.PUT_LINE(
            'REGISTRAR_LOG table created successfully.'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'REGISTRAR_LOG already exists; preserved.'
        );

    END IF;
END;
/

-- ============================================================
-- 3. CREATE REGISTRAR_LOG_SEQ ONLY IF IT DOES NOT EXIST
-- ============================================================

DECLARE
    v_sequence_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_sequence_count
    FROM user_sequences
    WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_sequence_count = 0 THEN

        EXECUTE IMMEDIATE '
            CREATE SEQUENCE registrar_log_seq
            START WITH 1
            INCREMENT BY 1
            NOCACHE
            NOCYCLE';

        DBMS_OUTPUT.PUT_LINE(
            'REGISTRAR_LOG_SEQ sequence created successfully.'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'REGISTRAR_LOG_SEQ already exists; preserved.'
        );

    END IF;
END;
/

-- ============================================================
-- 4. BASELINE TABLE COUNTS
-- ============================================================

PROMPT
PROMPT ==================================================
PROMPT PHASE 0 - BASELINE TABLE COUNTS
PROMPT ==================================================

SELECT 'STUDENTS' AS table_name,
       COUNT(*) AS row_count
FROM students

UNION ALL

SELECT 'COURSES',
       COUNT(*)
FROM courses

UNION ALL

SELECT 'ENROLLMENTS',
       COUNT(*)
FROM enrollments

UNION ALL

SELECT 'REGISTRAR_LOG',
       COUNT(*)
FROM registrar_log

ORDER BY 1;

-- ============================================================
-- 5. TUITION BASELINE FOR STUDENTS 1001-1010
-- Tuition = Active credits x RWF 150,000
-- ============================================================

PROMPT
PROMPT ==================================================
PROMPT PHASE 0 - TUITION BASELINE FOR STUDENTS 1001-1010
PROMPT ==================================================

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    COUNT(e.enrollment_id) AS active_enrollments,
    NVL(SUM(c.credits), 0) AS active_credits,
    NVL(SUM(c.credits), 0) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
    AND e.status = 'Enrolled'
LEFT JOIN courses c
    ON e.course_id = c.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
ORDER BY s.student_id;

-- ============================================================
-- 6. COMPUTER SCIENCE GRADE DISTRIBUTION
-- Grade rules:
-- A = 90 and above
-- B = 80 to below 90
-- C = 70 to below 80
-- D = 60 to below 70
-- F = below 60
-- Ungraded = NULL score
-- ============================================================

PROMPT
PROMPT ==================================================
PROMPT PHASE 0 - COMPUTER SCIENCE GRADE DISTRIBUTION
PROMPT ==================================================

SELECT
    c.course_id,
    c.course_code,
    c.course_name,

    SUM(
        CASE
            WHEN e.score >= 90 THEN 1
            ELSE 0
        END
    ) AS grade_a,

    SUM(
        CASE
            WHEN e.score >= 80 AND e.score < 90 THEN 1
            ELSE 0
        END
    ) AS grade_b,

    SUM(
        CASE
            WHEN e.score >= 70 AND e.score < 80 THEN 1
            ELSE 0
        END
    ) AS grade_c,

    SUM(
        CASE
            WHEN e.score >= 60 AND e.score < 70 THEN 1
            ELSE 0
        END
    ) AS grade_d,

    SUM(
        CASE
            WHEN e.score < 60 THEN 1
            ELSE 0
        END
    ) AS grade_f,

    SUM(
        CASE
            WHEN e.score IS NULL THEN 1
            ELSE 0
        END
    ) AS ungraded

FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
    AND e.status = 'Enrolled'
WHERE c.course_code LIKE 'CS%'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name
ORDER BY c.course_id;

-- ============================================================
-- 7. CURRENT PACKAGE AND STANDALONE OBJECT STATUS
-- ============================================================

PROMPT
PROMPT ==================================================
PROMPT PHASE 0 - CURRENT DATABASE OBJECT STATUS
PROMPT ==================================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN (
    'PACKAGE',
    'PACKAGE BODY',
    'PROCEDURE',
    'FUNCTION'
)
ORDER BY
    object_type,
    object_name;

-- ============================================================
-- 8. REGISTRAR_LOG TABLE STRUCTURE
-- ============================================================

PROMPT
PROMPT ==================================================
PROMPT PHASE 0 - REGISTRAR_LOG TABLE STRUCTURE
PROMPT ==================================================

SELECT
    column_id,
    column_name,
    data_type,
    data_length,
    nullable,
    data_default
FROM user_tab_columns
WHERE table_name = 'REGISTRAR_LOG'
ORDER BY column_id;

-- ============================================================
-- 9. REGISTRAR_LOG SEQUENCE INFORMATION
-- ============================================================

PROMPT
PROMPT ==================================================
PROMPT PHASE 0 - REGISTRAR_LOG SEQUENCE INFORMATION
PROMPT ==================================================

SELECT
    sequence_name,
    min_value,
    max_value,
    increment_by,
    last_number,
    cache_size,
    cycle_flag
FROM user_sequences
WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

-- ============================================================
-- END OF PHASE 0
-- ============================================================

PROMPT
PROMPT ==================================================
PROMPT PHASE 0 BASELINE SCRIPT COMPLETED
PROMPT ==================================================