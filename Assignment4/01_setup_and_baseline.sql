/* ============================================================================
   ASSIGNMENT 4 - THE AUCA REGISTRAR MODULE
   Script  : 01_setup_and_baseline.sql   (Phase 0 - Setup and SQL baseline)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   Database: Oracle XEPDB1, lecturer schema
             (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS)
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- ============================================================================
-- 0.1  The log table REGISTRAR_LOG and the sequence REGISTRAR_LOG_SEQ
-- ============================================================================
-- The script must run without errors on a fresh database AND when it is run a
-- second time, so the old objects are dropped first. ORA-00942 (table does not
-- exist) and ORA-02289 (sequence does not exist) are ignored on a fresh run.
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -942 THEN
      RAISE;
    END IF;
END;
/

BEGIN
  EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -2289 THEN
      RAISE;
    END IF;
END;
/

CREATE TABLE registrar_log (
  log_id      NUMBER         CONSTRAINT registrar_log_pk PRIMARY KEY,
  action      VARCHAR2(30)   NOT NULL
              CONSTRAINT registrar_log_action_ck
              CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                                'SCORE_REJECTED', 'GPA_UPDATE')),
  student_id  NUMBER,
  course_id   NUMBER,
  details     VARCHAR2(400),
  logged_by   VARCHAR2(30)   DEFAULT USER,
  logged_at   DATE           DEFAULT SYSDATE
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE;

-- Quick structure check
SELECT column_name, data_type, data_length, nullable, data_default
  FROM user_tab_columns
 WHERE table_name = 'REGISTRAR_LOG'
 ORDER BY column_id;

-- ============================================================================
-- 0.2  SQL baseline - snapshot of the data before the module exists
-- ============================================================================

-- ----------------------------------------------------------------------------
-- (a) Capacity overview
--     Active enrollments are filtered in the ON clause, not in WHERE, so a
--     course with no Active enrollment keeps its row (count = 0) instead of
--     being removed by the outer join. NULLIF protects against max_students = 0.
-- ----------------------------------------------------------------------------
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                   AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                  AS seats_left,
       ROUND(COUNT(e.enrollment_id) * 100
             / NULLIF(c.max_students, 0), 1)                    AS fill_rate_pct
  FROM courses c
  LEFT JOIN enrollments e
         ON e.course_id = c.course_id
        AND e.status    = 'Active'
 GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
 ORDER BY fill_rate_pct DESC NULLS LAST, c.course_code;

-- ----------------------------------------------------------------------------
-- (b) GPA check
--     R7: GPA = average graded score / 25, 2 decimals, never above 4.00.
--     Only students with at least one graded course have an R7 GPA, so the
--     inner query groups graded rows only (score IS NOT NULL).
-- ----------------------------------------------------------------------------
SELECT s.student_id,
       s.first_name || ' ' || s.last_name             AS student_name,
       s.gpa                                          AS stored_gpa,
       g.r7_gpa,
       ROUND(ABS(s.gpa - g.r7_gpa), 2)                AS difference
  FROM students s
  JOIN (SELECT student_id,
               LEAST(ROUND(AVG(score) / 25, 2), 4)    AS r7_gpa
          FROM enrollments
         WHERE score IS NOT NULL
         GROUP BY student_id) g
    ON g.student_id = s.student_id
 WHERE ABS(s.gpa - g.r7_gpa) > 0.5
 ORDER BY difference DESC, s.student_id;

-- ----------------------------------------------------------------------------
-- (c) Waiting for grades
--     EXISTS selects the students, a scalar subquery counts the ungraded
--     courses - no join, as the task requires.
-- ----------------------------------------------------------------------------
SELECT s.student_id,
       s.first_name || ' ' || s.last_name             AS student_name,
       (SELECT COUNT(*)
          FROM enrollments e
         WHERE e.student_id = s.student_id
           AND e.score IS NULL)                       AS ungraded_courses
  FROM students s
 WHERE EXISTS (SELECT 1
                 FROM enrollments e
                WHERE e.student_id = s.student_id
                  AND e.score IS NULL)
 ORDER BY ungraded_courses DESC, s.student_id;
