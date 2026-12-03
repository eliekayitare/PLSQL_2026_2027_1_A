
-- ============================================================
-- ASSIGNMENT 5: AUCA REGISTRAR MODULE 2.0
-- Course: INSY 8311 - Database Development with PL/SQL
-- File: 01_setup_and_baseline.sql
-- Phase 0: Setup and SQL Baseline
-- Names: INEMA MARIE MERVEILLE
-- Student ID: 29137
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 0.1 CREATE REGISTRAR_LOG TABLE AND SEQUENCE
-- ============================================================

DECLARE
    v_table_cnt NUMBER;
    v_seq_cnt   NUMBER;
    v_next_id   NUMBER;
BEGIN
    -- Step A: Create REGISTRAR_LOG if it does not exist

    SELECT COUNT(*)
    INTO v_table_cnt
    FROM USER_TABLES
    WHERE TABLE_NAME = 'REGISTRAR_LOG';

    IF v_table_cnt = 0 THEN

        EXECUTE IMMEDIATE '
            CREATE TABLE REGISTRAR_LOG (
                log_id NUMBER
                    CONSTRAINT pk_registrar_log PRIMARY KEY,

                action VARCHAR2(30) NOT NULL
                    CONSTRAINT chk_registrar_log_action
                    CHECK (
                        action IN (
                            ''ENROLL'',
                            ''ENROLL_REJECTED'',
                            ''SCORE'',
                            ''SCORE_REJECTED'',
                            ''GPA_UPDATE''
                        )
                    ),

                student_id NUMBER,
                course_id NUMBER,
                details VARCHAR2(400),
                logged_by VARCHAR2(30) DEFAULT USER,
                logged_at DATE DEFAULT SYSDATE
            )';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table created.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table already exists.');
    END IF;

    -- Step B: Create REGISTRAR_LOG_SEQ if it does not exist

    SELECT COUNT(*)
    INTO v_seq_cnt
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

    IF v_seq_cnt = 0 THEN

        SELECT NVL(MAX(LOG_ID), 0) + 1
        INTO v_next_id
        FROM REGISTRAR_LOG;

        EXECUTE IMMEDIATE
            'CREATE SEQUENCE REGISTRAR_LOG_SEQ START WITH '
            || v_next_id
            || ' INCREMENT BY 1 NOCACHE';

        DBMS_OUTPUT.PUT_LINE(
            'REGISTRAR_LOG_SEQ created. Starting value: '
            || v_next_id
        );

    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists.');
    END IF;

END;
/

-- ============================================================
-- VERIFY TABLE AND SEQUENCE
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN (
    'REGISTRAR_LOG',
    'REGISTRAR_LOG_SEQ'
)
ORDER BY OBJECT_NAME;

-- ============================================================
-- CHECK ENROLLMENT SEQUENCE
-- ============================================================

SELECT
    (SELECT MAX(ENROLLMENT_ID)
     FROM ENROLLMENTS) AS MAX_ENROLLMENT_ID,

    (SELECT LAST_NUMBER
     FROM USER_SEQUENCES
     WHERE SEQUENCE_NAME = 'ENROLLMENT_SEQ') AS ENROLLMENT_SEQ_NEXT
FROM DUAL;

-- ============================================================
-- 0.2 SQL BASELINE QUERIES
-- ============================================================

-- QUERY 1: TUITION BASELINE FOR STUDENTS 1001 TO 1010

SELECT
    S.STUDENT_ID,
    S.FIRST_NAME || ' ' || S.LAST_NAME AS FULL_NAME,
    COUNT(E.ENROLLMENT_ID) AS ACTIVE_ENROLLMENTS,
    NVL(SUM(C.CREDITS), 0) AS TOTAL_CREDITS,
    NVL(SUM(C.CREDITS), 0) * 150000 AS TUITION_RWF
FROM STUDENTS S
LEFT JOIN ENROLLMENTS E
    ON E.STUDENT_ID = S.STUDENT_ID
    AND E.STATUS = 'Active'
LEFT JOIN COURSES C
    ON C.COURSE_ID = E.COURSE_ID
WHERE S.STUDENT_ID BETWEEN 1001 AND 1010
GROUP BY
    S.STUDENT_ID,
    S.FIRST_NAME,
    S.LAST_NAME
ORDER BY S.STUDENT_ID;

-- QUERY 2: GRADE DISTRIBUTION FOR COMPUTER SCIENCE COURSES

SELECT
    C.COURSE_CODE,

    COUNT(CASE
        WHEN E.SCORE >= 90 THEN 1
    END) AS GRADE_A,

    COUNT(CASE
        WHEN E.SCORE >= 80 AND E.SCORE < 90 THEN 1
    END) AS GRADE_B,

    COUNT(CASE
        WHEN E.SCORE >= 70 AND E.SCORE < 80 THEN 1
    END) AS GRADE_C,

    COUNT(CASE
        WHEN E.SCORE >= 60 AND E.SCORE < 70 THEN 1
    END) AS GRADE_D,

    COUNT(CASE
        WHEN E.SCORE < 60 THEN 1
    END) AS GRADE_F,

    COUNT(CASE
        WHEN E.ENROLLMENT_ID IS NOT NULL
             AND E.SCORE IS NULL THEN 1
    END) AS UNGRADED

FROM COURSES C
LEFT JOIN ENROLLMENTS E
    ON E.COURSE_ID = C.COURSE_ID
WHERE UPPER(C.DEPARTMENT) = 'COMPUTER SCIENCE'
GROUP BY C.COURSE_CODE
ORDER BY C.COURSE_CODE;

-- QUERY 3: CURRENT STANDALONE FUNCTIONS AND PROCEDURES

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY OBJECT_TYPE, OBJECT_NAME;

-- ============================================================
-- END OF PHASE 0
-- ============================================================
