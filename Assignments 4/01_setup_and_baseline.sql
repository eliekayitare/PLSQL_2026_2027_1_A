ID:20252SEN235  NAME:Murisa Francine
-- FILE    : 01_setup_and_baseline.sql   (Phase 0 - Setup and SQL baseline)
-- Purpose : 0.1 creates the REGISTRAR_LOG table and REGISTRAR_LOG_SEQ
--           0.2 takes a plain-SQL snapshot of the data (capacity, GPA
--               check, students waiting for grades) for later comparison
-- Rules   : R8 (log table that every module object writes to
-- Note    : Safe to re-run: the log table/sequence are dropped first if
--           they already exist.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 0.1  Log table and sequence (dropped first so the script can re-run)
-- ---------------------------------------------------------------------
DECLARE
  v_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
  IF v_count > 0 THEN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
  END IF;
  SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
  IF v_count > 0 THEN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
  END IF;
END;
/

CREATE TABLE registrar_log (
  log_id     NUMBER        CONSTRAINT registrar_log_pk PRIMARY KEY,
  action     VARCHAR2(30)  NOT NULL
             CONSTRAINT registrar_log_action_ck
             CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                               'SCORE_REJECTED', 'GPA_UPDATE')),
  student_id NUMBER,
  course_id  NUMBER,
  details    VARCHAR2(400),
  logged_by  VARCHAR2(30)  DEFAULT USER,
  logged_at  DATE          DEFAULT SYSDATE
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE;

-- ---------------------------------------------------------------------
-- 0.2 (a) Capacity overview: every course (also those with no
--         enrollments), Active enrollments, seats left, fill rate %.
-- ---------------------------------------------------------------------
COLUMN course_code  FORMAT A8
COLUMN course_name  FORMAT A42
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                   AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                  AS seats_left,
       ROUND(COUNT(e.enrollment_id) * 100 / c.max_students, 1)  AS fill_rate_pct
FROM   courses c
       LEFT JOIN enrollments e
              ON e.course_id = c.course_id
             AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER  BY fill_rate_pct DESC, c.course_code;

-- ---------------------------------------------------------------------
-- 0.2 (b) GPA check: stored GPA differs by more than 0.5 from the GPA
--         rule R7 would give (average graded score / 25, 2 dp, max 4).
-- ---------------------------------------------------------------------
COLUMN student_name FORMAT A30
SELECT s.student_id,
       s.first_name || ' ' || s.last_name           AS student_name,
       s.gpa                                        AS stored_gpa,
       LEAST(ROUND(AVG(e.score) / 25, 2), 4)        AS r7_gpa,
       ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4)) AS difference
FROM   students s
       JOIN enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4)) > 0.5
ORDER  BY difference DESC;

-- ---------------------------------------------------------------------
-- 0.2 (c) Waiting for grades: students with at least one enrollment
--         without a score (EXISTS + scalar subquery, no join).
-- ---------------------------------------------------------------------
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.student_id = s.student_id
        AND    e.score IS NULL)           AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER  BY ungraded_courses DESC, s.student_id;
