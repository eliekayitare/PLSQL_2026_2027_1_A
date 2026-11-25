-- ===========================================
-- SCRIPT  : 01_setup_and_baseline.sql (Phase 0)
-- Purpose : 0.1 Log table setup (works whether or not it exists)
--           0.2 SQL baseline: tuition, grade distribution, current objects
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- 0.1  LOG TABLE AND SEQUENCE
-- Checks the data dictionary first; creates REGISTRAR_LOG and
-- REGISTRAR_LOG_SEQ with EXECUTE IMMEDIATE only when missing,
-- so the script runs correctly in both cases.
-- ===========================================
DECLARE
  v_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count
  FROM user_tables WHERE table_name = 'REGISTRAR_LOG';

  IF v_count = 0 THEN
    EXECUTE IMMEDIATE '
      CREATE TABLE registrar_log (
        log_id     NUMBER PRIMARY KEY,
        action     VARCHAR2(30) NOT NULL
                   CONSTRAINT chk_reglog_action CHECK (action IN
                   (''ENROLL'',''ENROLL_REJECTED'',''SCORE'',
                    ''SCORE_REJECTED'',''GPA_UPDATE'')),
        student_id NUMBER,
        course_id  NUMBER,
        details    VARCHAR2(400),
        logged_by  VARCHAR2(30) DEFAULT USER,
        logged_at  DATE DEFAULT SYSDATE
      )';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept.');
  END IF;

  SELECT COUNT(*) INTO v_count
  FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

  IF v_count = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept.');
  END IF;
END;
/

-- ===========================================
-- 0.2  SQL BASELINE (three plain SQL queries; output is compared
--      later with what the packages produce)
-- ===========================================

-- 0.2a TUITION BASELINE: students 1001-1010
--      Active enrollments, total credits, tuition = credits * 150,000.
--      LEFT JOINs keep students with no enrollments (shown as 0).
PROMPT === 0.2a Tuition baseline (students 1001-1010) ===
SELECT s.student_id,
       s.first_name || ' ' || s.last_name  AS full_name,
       COUNT(e.enrollment_id)              AS active_enrollments,
       NVL(SUM(c.credits), 0)              AS total_credits,
       NVL(SUM(c.credits), 0) * 150000     AS tuition
FROM   students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
                       AND e.status = 'Active'
LEFT JOIN courses c     ON c.course_id = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

-- 0.2b GRADE DISTRIBUTION: every Computer Science course
--      Letter grades come from the score with CASE (rule R6),
--      not from the stored grade column. Also counts ungraded enrollments.
PROMPT === 0.2b Grade distribution, Computer Science ===
SELECT c.course_code,
       SUM(CASE WHEN e.score >= 90 THEN 1 ELSE 0 END)                  AS a_count,
       SUM(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 ELSE 0 END) AS b_count,
       SUM(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 ELSE 0 END) AS c_count,
       SUM(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 ELSE 0 END) AS d_count,
       SUM(CASE WHEN e.score < 60 THEN 1 ELSE 0 END)                   AS f_count,
       SUM(CASE WHEN e.enrollment_id IS NOT NULL AND e.score IS NULL
                THEN 1 ELSE 0 END)                                     AS ungraded
FROM   courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
WHERE  c.department = 'Computer Science'
GROUP BY c.course_code
ORDER BY c.course_code;

-- 0.2c CURRENT OBJECTS: functions and procedures in this schema
--      These are the objects the packages will replace (see Phase 5).
PROMPT === 0.2c Current standalone functions and procedures ===
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;