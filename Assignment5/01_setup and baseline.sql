-- =====================================================
-- Project : Registrar Module 2.0 - Assignment 5
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Phase   : 0 - Setup and SQL Baseline
-- Author  : Alaa Balhusn
-- ID      : 28530
-- =====================================================

-- =====================================================
-- QUESTION 0.1: REGISTRAR LOG TABLE AND SEQUENCE
-- Purpose : Verify the existence of REGISTRAR_LOG
--           and REGISTRAR_LOG_SEQ.
--           Create them only if they do not exist.
-- Author  : Alaa Balhusn | ID: 28530
-- =====================================================

-- Check and create REGISTRAR_LOG if it does not exist
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM USER_TABLES
    WHERE TABLE_NAME = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE REGISTRAR_LOG (
                LOG_ID NUMBER PRIMARY KEY,
                ACTION VARCHAR2(30) NOT NULL,
                STUDENT_ID NUMBER,
                COURSE_ID NUMBER,
                DETAILS VARCHAR2(400),
                LOGGED_BY VARCHAR2(30) DEFAULT USER,
                LOGGED_AT DATE DEFAULT SYSDATE,
                CONSTRAINT CHK_REGISTRAR_ACTION
                CHECK (ACTION IN (
                    'ENROLL',
                    'ENROLL_REJECTED',
                    'SCORE',
                    'SCORE_REJECTED',
                    'GPA_UPDATE'
                ))
            )
        ]';
    END IF;
END;
/

-- Check and create REGISTRAR_LOG_SEQ if it does not exist
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE SEQUENCE REGISTRAR_LOG_SEQ
             START WITH 1
             INCREMENT BY 1';
    END IF;
END;
/

SELECT
    CONSTRAINT_NAME,
    CONSTRAINT_TYPE,
    STATUS
FROM USER_CONSTRAINTS
WHERE TABLE_NAME = 'REGISTRAR_LOG';

SELECT
    COLUMN_NAME,
    DATA_DEFAULT,
    DATA_LENGTH
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'REGISTRAR_LOG'
ORDER BY COLUMN_ID;

-- =====================================================
-- QUESTION 0.2(a): TUITION BASELINE
-- Purpose : Display students 1001 to 1010, their full
--           names, active enrollments, total credits
--           and tuition (150,000 RWF per credit).
-- Author  : Alaa Balhusn | ID: 28530
-- =====================================================
SELECT
    s.STUDENT_ID,
    s.FIRST_NAME || ' ' || s.LAST_NAME AS FULL_NAME,
    COUNT(e.ENROLLMENT_ID) AS ACTIVE_ENROLLMENTS,
    NVL(SUM(c.CREDITS), 0) AS TOTAL_CREDITS,
    NVL(SUM(c.CREDITS), 0) * 150000 AS TUITION_RWF
FROM STUDENTS s
LEFT JOIN ENROLLMENTS e
    ON s.STUDENT_ID = e.STUDENT_ID
    AND e.STATUS = 'Active'
LEFT JOIN COURSES c
    ON e.COURSE_ID = c.COURSE_ID
WHERE s.STUDENT_ID BETWEEN 1001 AND 1010
GROUP BY
    s.STUDENT_ID,
    s.FIRST_NAME,
    s.LAST_NAME
ORDER BY s.STUDENT_ID;

-- =====================================================
-- QUESTION 0.2(b): GRADE DISTRIBUTION
-- Purpose : Display the grade distribution for all
--           Computer Science courses using CASE.
--           Calculate grades from SCORE, not GRADE.
-- Author  : Alaa Balhusn | ID: 28530
-- =====================================================
SELECT
    c.COURSE_CODE,
    COUNT(CASE
        WHEN e.SCORE >= 90 THEN 1
    END) AS GRADE_A,

    COUNT(CASE
        WHEN e.SCORE >= 80 AND e.SCORE < 90 THEN 1
    END) AS GRADE_B,

    COUNT(CASE
        WHEN e.SCORE >= 70 AND e.SCORE < 80 THEN 1
    END) AS GRADE_C,

    COUNT(CASE
        WHEN e.SCORE >= 60 AND e.SCORE < 70 THEN 1
    END) AS GRADE_D,

    COUNT(CASE
        WHEN e.SCORE < 60 THEN 1
    END) AS GRADE_F,

    COUNT(CASE
        WHEN e.SCORE IS NULL THEN 1
    END) AS UNGRADED

FROM COURSES c
LEFT JOIN ENROLLMENTS e
    ON c.COURSE_ID = e.COURSE_ID
WHERE c.DEPARTMENT = 'Computer Science'
GROUP BY c.COURSE_CODE
ORDER BY c.COURSE_CODE;

-- =====================================================
-- QUESTION 0.2(c): CURRENT DATABASE OBJECTS
-- Purpose : Display all standalone FUNCTIONS and
--           PROCEDURES in the current schema and
--           their compilation status.
-- Author  : Alaa Balhusn | ID: 28530
-- =====================================================
SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY OBJECT_TYPE, OBJECT_NAME;

--=======================================================
--END OF PHASE 0
--=======================================================

