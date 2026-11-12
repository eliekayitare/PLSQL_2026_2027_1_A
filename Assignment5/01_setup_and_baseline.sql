/* ============================================================================
   ASSIGNMENT 5 - REGISTRAR MODULE 2.0 (PACKAGES)
   Script  : 01_setup_and_baseline.sql   (Phase 0 - Setup and SQL baseline)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   Database: Oracle XEPDB1, lecturer schema
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN student_name FORMAT A20
COLUMN object_name  FORMAT A26
COLUMN object_type  FORMAT A10
COLUMN status       FORMAT A8

-- ============================================================================
-- 0.1  REGISTRAR_LOG and REGISTRAR_LOG_SEQ
--      Kept if they already exist (Assignment 4), created otherwise.
--      USER_TABLES / USER_SEQUENCES are checked first and the DDL runs through
--      EXECUTE IMMEDIATE only when the object is missing, so the script works
--      on a fresh database and on a database that already has them.
-- ============================================================================
DECLARE
  v_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count
    FROM user_tables
   WHERE table_name = 'REGISTRAR_LOG';

  IF v_count = 0 THEN
    EXECUTE IMMEDIATE q'[
      CREATE TABLE registrar_log (
        log_id      NUMBER        CONSTRAINT registrar_log_pk PRIMARY KEY,
        action      VARCHAR2(30)  NOT NULL
                    CONSTRAINT registrar_log_action_ck
                    CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                                      'SCORE_REJECTED', 'GPA_UPDATE')),
        student_id  NUMBER,
        course_id   NUMBER,
        details     VARCHAR2(400),
        logged_by   VARCHAR2(30)  DEFAULT USER,
        logged_at   DATE          DEFAULT SYSDATE
      )]';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept.');
  END IF;

  SELECT COUNT(*) INTO v_count
    FROM user_sequences
   WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

  IF v_count = 0 THEN
    EXECUTE IMMEDIATE
      'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept.');
  END IF;
END;
/

-- ============================================================================
-- 0.2  SQL baseline
-- ============================================================================

-- ----------------------------------------------------------------------------
-- (a) Tuition baseline for students 1001-1010 (R10: 150,000 per credit)
--     Active is tested in the ON clause so a student without Active
--     enrollments keeps his row; NVL turns the empty SUM into 0.
-- ----------------------------------------------------------------------------
SELECT s.student_id,
       s.first_name || ' ' || s.last_name          AS student_name,
       COUNT(e.enrollment_id)                      AS active_enrollments,
       NVL(SUM(c.credits), 0)                      AS total_credits,
       NVL(SUM(c.credits), 0) * 150000             AS tuition
  FROM students s
  LEFT JOIN enrollments e
         ON e.student_id = s.student_id
        AND e.status     = 'Active'
  LEFT JOIN courses c
         ON c.course_id  = e.course_id
 WHERE s.student_id BETWEEN 1001 AND 1010
 GROUP BY s.student_id, s.first_name, s.last_name
 ORDER BY s.student_id;

-- ----------------------------------------------------------------------------
-- (b) Grade distribution per Computer Science course (R6), calculated from
--     the score with CASE - the stored grade column is not used.
-- ----------------------------------------------------------------------------
SELECT c.course_code,
       COUNT(CASE WHEN e.score >= 90                    THEN 1 END) AS a_count,
       COUNT(CASE WHEN e.score >= 80 AND e.score < 90   THEN 1 END) AS b_count,
       COUNT(CASE WHEN e.score >= 70 AND e.score < 80   THEN 1 END) AS c_count,
       COUNT(CASE WHEN e.score >= 60 AND e.score < 70   THEN 1 END) AS d_count,
       COUNT(CASE WHEN e.score < 60                     THEN 1 END) AS f_count,
       COUNT(CASE WHEN e.enrollment_id IS NOT NULL
                   AND e.score IS NULL                  THEN 1 END) AS ungraded
  FROM courses c
  LEFT JOIN enrollments e
         ON e.course_id = c.course_id
 WHERE c.department = 'Computer Science'
 GROUP BY c.course_code
 ORDER BY c.course_code;

-- ----------------------------------------------------------------------------
-- (c) Current standalone functions and procedures (to be replaced)
-- ----------------------------------------------------------------------------
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;
