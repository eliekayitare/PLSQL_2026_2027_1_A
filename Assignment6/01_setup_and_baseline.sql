/* ============================================================================
   ASSIGNMENT 6 - GUARDING THE REGISTRAR DATA (TRIGGERS)
   Script  : 01_setup_and_baseline.sql   (Phase 0 - Setup and SQL baseline)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   Requires: the Assignment 5 packages (reg_constants_pkg, reg_util_pkg,
             registrar_pkg, report_pkg) already installed in the schema.
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN student_name  FORMAT A20
COLUMN email         FORMAT A26
COLUMN first_name    FORMAT A12
COLUMN last_name     FORMAT A12
COLUMN stored_grade  FORMAT A12
COLUMN correct_grade FORMAT A13
COLUMN column_name   FORMAT A14
COLUMN data_type     FORMAT A10
COLUMN enrollments_type FORMAT A16

-- ============================================================================
-- 0.1  ENROLLMENT_AUDIT and ENROLLMENT_AUDIT_SEQ
--      Created only when missing (USER_TABLES / USER_SEQUENCES are checked
--      first), so an existing audit history is never thrown away when the
--      script is run again. The old_/new_ columns copy the data types of
--      ENROLLMENTS.status (VARCHAR2(20)), score (NUMBER) and grade
--      (VARCHAR2(2)).
-- ============================================================================
DECLARE
  v_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE q'[
      CREATE TABLE enrollment_audit (
        audit_id       NUMBER        CONSTRAINT enrollment_audit_pk PRIMARY KEY,
        enrollment_id  NUMBER,
        student_id     NUMBER,
        course_id      NUMBER,
        action         CHAR(1)       NOT NULL
                       CONSTRAINT enrollment_audit_action_ck
                       CHECK (action IN ('I', 'U', 'D')),
        old_status     VARCHAR2(20),
        new_status     VARCHAR2(20),
        old_score      NUMBER,
        new_score      NUMBER,
        old_grade      VARCHAR2(2),
        new_grade      VARCHAR2(2),
        changed_by     VARCHAR2(30)  DEFAULT USER,
        changed_at     TIMESTAMP     DEFAULT SYSTIMESTAMP
      )]';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept.');
  END IF;

  SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept.');
  END IF;
END;
/

-- Check that the audit columns match ENROLLMENTS
SELECT t.column_name, t.data_type, t.data_length,
       e.data_type AS enrollments_type, e.data_length AS enrollments_length
  FROM user_tab_columns t
  LEFT JOIN user_tab_columns e
         ON e.table_name  = 'ENROLLMENTS'
        AND e.column_name = REGEXP_REPLACE(t.column_name, '^(OLD|NEW)_')
 WHERE t.table_name = 'ENROLLMENT_AUDIT'
 ORDER BY t.column_id;

-- ============================================================================
-- 0.2  SQL baseline - how clean is the data before any trigger exists?
-- ============================================================================

-- ----------------------------------------------------------------------------
-- (a) Grade mismatches: stored grade differs from the R5 grade of the score
-- ----------------------------------------------------------------------------
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name           AS student_name,
       c.course_code,
       e.score,
       e.grade                                      AS stored_grade,
       CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE                    'F'
       END                                          AS correct_grade
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses  c ON c.course_id  = e.course_id
 WHERE e.score IS NOT NULL
   AND NVL(e.grade, '-') != CASE
                              WHEN e.score >= 90 THEN 'A'
                              WHEN e.score >= 80 THEN 'B'
                              WHEN e.score >= 70 THEN 'C'
                              WHEN e.score >= 60 THEN 'D'
                              ELSE                    'F'
                            END
 ORDER BY e.enrollment_id;

-- ----------------------------------------------------------------------------
-- (b) Capacity check: courses with more Active enrollments than seats
--     (an empty result means no course is over capacity)
-- ----------------------------------------------------------------------------
SELECT c.course_code,
       c.max_students,
       COUNT(*)                                     AS active_enrollments
  FROM courses c
  JOIN enrollments e
    ON e.course_id = c.course_id
   AND e.status    = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
 ORDER BY c.course_code;

-- ----------------------------------------------------------------------------
-- (c) Formatting check: e-mail not lower case, or names not in proper case
-- ----------------------------------------------------------------------------
SELECT student_id, first_name, last_name, email
  FROM students
 WHERE email      != LOWER(email)
    OR first_name != INITCAP(first_name)
    OR last_name  != INITCAP(last_name)
 ORDER BY student_id;
