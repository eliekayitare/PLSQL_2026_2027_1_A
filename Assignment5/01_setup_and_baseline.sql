-- ===========================================
-- SCRIPT  : 01_setup_and_baseline
-- Purpose : Phase 0 - log table + SQL baseline
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
  v_exists NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_exists
    FROM user_tables WHERE table_name = 'REGISTRAR_LOG';

  IF v_exists = 0 THEN
    EXECUTE IMMEDIATE q'[
      CREATE TABLE registrar_log (
        log_id      NUMBER PRIMARY KEY,
        action      VARCHAR2(30)  NOT NULL,
        student_id  NUMBER,
        course_id   NUMBER,
        details     VARCHAR2(400),
        logged_by   VARCHAR2(30)  DEFAULT USER,
        logged_at   DATE          DEFAULT SYSDATE,
        CONSTRAINT ck_reg_log_action CHECK (action IN
          ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE'))
      )]';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept.');
  END IF;
END;
/

DECLARE
  v_exists NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_exists
    FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
  IF v_exists = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept.');
  END IF;
END;
/

PROMPT ===== Tuition baseline (students 1001-1010) =====
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       NVL(COUNT(e.enrollment_id), 0)     AS active_enrollments,
       NVL(SUM(c.credits), 0)             AS total_credits,
       NVL(SUM(c.credits), 0) * 150000    AS tuition
  FROM students s
  LEFT JOIN enrollments e
         ON e.student_id = s.student_id
        AND e.status = 'Active'
  LEFT JOIN courses c
         ON c.course_id = e.course_id
 WHERE s.student_id BETWEEN 1001 AND 1010
 GROUP BY s.student_id, s.first_name, s.last_name
 ORDER BY s.student_id;

PROMPT ===== Grade distribution (Computer Science) =====
SELECT c.course_code,
       SUM(CASE WHEN e.score >= 90                          THEN 1 ELSE 0 END) AS a_count,
       SUM(CASE WHEN e.score >= 80 AND e.score <  90        THEN 1 ELSE 0 END) AS b_count,
       SUM(CASE WHEN e.score >= 70 AND e.score <  80        THEN 1 ELSE 0 END) AS c_count,
       SUM(CASE WHEN e.score >= 60 AND e.score <  70        THEN 1 ELSE 0 END) AS d_count,
       SUM(CASE WHEN e.score <  60                          THEN 1 ELSE 0 END) AS f_count,
       SUM(CASE WHEN e.score IS NULL                        THEN 1 ELSE 0 END) AS ungraded
  FROM courses c
  LEFT JOIN enrollments e
         ON e.course_id = c.course_id AND e.status = 'Active'
 WHERE c.department = 'Computer Science'
 GROUP BY c.course_code
 ORDER BY c.course_code;

PROMPT ===== Current FUNCTION/PROCEDURE objects =====
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION','PROCEDURE')
   AND object_name NOT LIKE 'REG_%'
   AND object_name NOT LIKE 'REGISTRAR_PKG%'
   AND object_name NOT LIKE 'REPORT_PKG%'
 ORDER BY object_type, object_name;