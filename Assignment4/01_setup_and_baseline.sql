-- ===========================================
-- PHASE 0: Setup and SQL baseline
-- Course : INSY 8311 - Database Development with PL/SQL
-- Author : AHISHAKIYE Levis | ID: 27972
-- Run as : lecturer @ XEPDB1
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- 0.1 Re-run safety: drop the log table and sequence only if they already exist.
-- (On a fresh database both blocks do nothing, so the script runs without errors.)
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE registrar_log';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -942 THEN RAISE; END IF;   -- ORA-00942: table does not exist
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -2289 THEN RAISE; END IF;  -- ORA-02289: sequence does not exist
END;
/

-- 0.1 The log table (R8). The CHECK constraint limits ACTION to the five allowed values.
CREATE TABLE registrar_log (
  log_id     NUMBER PRIMARY KEY,
  action     VARCHAR2(30) NOT NULL
             CONSTRAINT chk_registrar_log_action CHECK
             (action IN ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE')),
  student_id NUMBER,
  course_id  NUMBER,
  details    VARCHAR2(400),
  logged_by  VARCHAR2(30) DEFAULT USER,
  logged_at  DATE DEFAULT SYSDATE
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

DESC registrar_log

-- 0.2a Capacity overview.
-- The Active filter is in the ON clause (not WHERE) so courses with no
-- Active enrollments still appear (LEFT JOIN).
COLUMN course_name FORMAT a30
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                  AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                 AS seats_left,
       ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1) AS fill_rate_pct
FROM   courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC, c.course_code;

-- 0.2b GPA check: stored GPA vs the GPA that rule R7 would give
-- (average graded score rounded to 2 dp, / 25, 2 dp, capped at 4.00).
COLUMN student_name FORMAT a25
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa                              AS stored_gpa,
       g.calc_gpa                         AS r7_gpa
FROM   students s
JOIN  (SELECT student_id,
              LEAST(4, ROUND(ROUND(AVG(score), 2) / 25, 2)) AS calc_gpa
       FROM   enrollments
       WHERE  score IS NOT NULL
       GROUP BY student_id) g
       ON g.student_id = s.student_id
WHERE  ABS(s.gpa - g.calc_gpa) > 0.5
ORDER BY s.student_id;

-- 0.2c Students waiting for grades (EXISTS and a subquery, no join).
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*) FROM enrollments e2
         WHERE e2.student_id = s.student_id AND e2.score IS NULL) AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1 FROM enrollments e
                WHERE e.student_id = s.student_id AND e.score IS NULL)
ORDER BY s.student_id;
