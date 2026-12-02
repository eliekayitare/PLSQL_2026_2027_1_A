-- =====================================================================
-- FILE   : 01_setup_and_baseline.sql   (Phase 0)
-- Project: INSY 8311 - Assignment 6 - Guarding the Registrar Data
-- Author : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- Part A: ENROLLMENT_AUDIT table and sequence
-- Column types are copied from ENROLLMENTS.
-- No foreign keys on purpose: a 'D' audit row must outlive the
-- enrollment it describes.
-- ---------------------------------------------------------------------
CREATE TABLE enrollment_audit (
  audit_id       NUMBER         CONSTRAINT pk_enrollment_audit PRIMARY KEY,
  enrollment_id  NUMBER,
  student_id     NUMBER,
  course_id      NUMBER,
  action         CHAR(1)        NOT NULL
                 CONSTRAINT chk_audit_action CHECK (action IN ('I','U','D')),
  old_status     VARCHAR2(20),
  new_status     VARCHAR2(20),
  old_score      NUMBER(5,2),
  new_score      NUMBER(5,2),
  old_grade      VARCHAR2(2),
  new_grade      VARCHAR2(2),
  changed_by     VARCHAR2(30)   DEFAULT USER,
  changed_at     TIMESTAMP      DEFAULT SYSTIMESTAMP
);

CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE;

-- Proof of creation
DESC enrollment_audit

SELECT sequence_name, increment_by, last_number
FROM   user_sequences
WHERE  sequence_name = 'ENROLLMENT_AUDIT_SEQ';

-- ---------------------------------------------------------------------
-- Part B: SQL baseline (run again at the end, in 07_trigger_management.sql)
-- ---------------------------------------------------------------------

-- Q1: Grade mismatches (rule R5)
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE WHEN e.score >= 90 THEN 'A'
            WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C'
            WHEN e.score >= 60 THEN 'D'
            ELSE 'F' END AS correct_grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '~') <> CASE WHEN e.score >= 90 THEN 'A'
                                 WHEN e.score >= 80 THEN 'B'
                                 WHEN e.score >= 70 THEN 'C'
                                 WHEN e.score >= 60 THEN 'D'
                                 ELSE 'F' END
ORDER  BY e.enrollment_id;

-- Q2: Capacity check (rule R4) - an empty result is a valid answer
SELECT c.course_id, c.course_code, c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

-- Q3: Formatting check (rule R1)
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER  BY student_id;

-- Row counts to copy into the README
SELECT (SELECT COUNT(*) FROM enrollments)                        AS enrollments,
       (SELECT COUNT(*) FROM enrollments WHERE score IS NOT NULL) AS scored,
       (SELECT COUNT(*) FROM students)                           AS students,
       (SELECT COUNT(*) FROM courses)                            AS courses
FROM   dual;

