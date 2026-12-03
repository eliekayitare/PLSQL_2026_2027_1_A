-- ============================================================
-- FILE   : 01_setup_and_baseline.sql
-- PHASE  : 0 
-- AUTHOR : [Cyubahiro Ivan]  |  ID: [28314]
-- ============================================================

-- 0.1 Log table. 
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE TABLE registrar_log (
            log_id      NUMBER PRIMARY KEY,
            action      VARCHAR2(30) NOT NULL,
            student_id  NUMBER,
            course_id   NUMBER,
            details     VARCHAR2(400),
            logged_by   VARCHAR2(30) DEFAULT USER,
            logged_at   DATE DEFAULT SYSDATE,
            CONSTRAINT chk_log_action CHECK (action IN
                (''ENROLL'',''ENROLL_REJECTED'',''SCORE'',''SCORE_REJECTED'',''GPA_UPDATE''))
        )';
        
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table and sequence created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table already exists. Skipping creation.');
    END IF;
END;
/

-- 0.2 SQL Baselines

-- Q1: 
SELECT  s.student_id,
        s.first_name || ' ' || s.last_name AS student_name,
        COUNT(e.enrollment_id) AS active_enrollments,
        NVL(SUM(c.credits), 0) AS total_credits,
        NVL(SUM(c.credits), 0) * 150000 AS tuition
FROM    students s
LEFT JOIN enrollments e ON s.student_id = e.student_id AND e.status = 'Active'
LEFT JOIN courses c ON e.course_id = c.course_id
WHERE   s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

-- Q2: 
SELECT  c.course_code,
        COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS A_count,
        COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS B_count,
        COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS C_count,
        COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS D_count,
        COUNT(CASE WHEN e.score < 60 THEN 1 END) AS F_count,
        COUNT(CASE WHEN e.score IS NULL THEN 1 END) AS ungraded_count
FROM    courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
WHERE   c.department = 'Computer Science'
GROUP BY c.course_code
ORDER BY c.course_code;

-- Q3: 
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND    (object_name LIKE 'FN_%' OR object_name LIKE 'PR_%')
ORDER  BY object_type, object_name;