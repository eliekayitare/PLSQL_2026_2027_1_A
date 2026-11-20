
-- =====================================================
-- ASSIGNMENT 5
-- PHASE 0: SETUP AND SQL BASELINE
-- PART 0.1: LOG TABLE VERIFICATION
-- Author: MUTWARE Shammah
-- ID: 20253SEN015
-- =====================================================

SET SERVEROUTPUT ON;

-- STEP 1: Verify database connection
SELECT USER AS CONNECTED_USER FROM DUAL;

SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS CONTAINER_NAME
FROM DUAL;

-- STEP 2: Check whether the log table exists
SELECT TABLE_NAME
FROM USER_TABLES
WHERE TABLE_NAME = 'REGISTRAR_LOG';

-- STEP 3: Check whether the sequence exists
SELECT SEQUENCE_NAME
FROM USER_SEQUENCES
WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

-- =====================================================
-- PHASE 0.1: CONDITIONAL CREATION OF LOG OBJECTS
-- =====================================================

DECLARE
    v_table_count NUMBER;
    v_seq_count   NUMBER;
    v_start_value NUMBER;
BEGIN
    -- Check whether REGISTRAR_LOG exists
    SELECT COUNT(*)
    INTO v_table_count
    FROM USER_TABLES
    WHERE TABLE_NAME = 'REGISTRAR_LOG';

    IF v_table_count = 0 THEN

        EXECUTE IMMEDIATE '
            CREATE TABLE REGISTRAR_LOG (
                log_id NUMBER PRIMARY KEY,
                action VARCHAR2(30) NOT NULL,
                student_id NUMBER,
                course_id NUMBER,
                details VARCHAR2(400),
                logged_by VARCHAR2(128) DEFAULT USER,
                logged_at DATE DEFAULT SYSDATE,
                CONSTRAINT chk_registrar_action
                CHECK (action IN (
                    ''ENROLL'',
                    ''ENROLL_REJECTED'',
                    ''SCORE'',
                    ''SCORE_REJECTED'',
                    ''GPA_UPDATE''
                ))
            )';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists. Kept.');
    END IF;

    -- Check whether REGISTRAR_LOG_SEQ exists
    SELECT COUNT(*)
    INTO v_seq_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

    IF v_seq_count = 0 THEN

        SELECT NVL(MAX(log_id), 0) + 1
        INTO v_start_value
        FROM REGISTRAR_LOG;

        EXECUTE IMMEDIATE
            'CREATE SEQUENCE REGISTRAR_LOG_SEQ
             START WITH ' || TO_CHAR(v_start_value) ||
            ' INCREMENT BY 1 NOCACHE';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists. Kept.');
    END IF;

END;
/

-- =====================================================
-- PHASE 0.2 - QUERY 1: TUITION BASELINE
-- Students 1001 to 1010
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

WHERE s.STUDENT_ID BETWEEN 1021 AND 1030

GROUP BY
    s.STUDENT_ID,
    s.FIRST_NAME,
    s.LAST_NAME

ORDER BY s.STUDENT_ID;
