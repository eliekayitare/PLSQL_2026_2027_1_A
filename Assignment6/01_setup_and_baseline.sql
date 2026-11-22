-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 6 (Project): Guarding the Registrar Data - Triggers
-- Phase 0 : Setup and SQL Baseline (10 pts)
-- Script  : 01_setup_and_baseline.sql
-- Run as  : lecturer (XEPDB1)
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- The script can be run again at any time: it first removes the
-- triggers of this project (if they exist) and the audit table and
-- sequence (if they exist), then creates the audit table again.
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ============================================================
-- 0.0  Clean start: drop the triggers of this project if they exist
--      (a trigger that refers to a dropped table would be invalid)
-- ============================================================
BEGIN
FOR r IN (SELECT trigger_name
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT',
'TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
'TRG_ENROLLMENTS_CAPACITY','TRG_ENROLLMENTS_MAINTENANCE', 'TRG_TRY_CAPACITY_ROW')) 
LOOP
EXECUTE IMMEDIATE 'DROP TRIGGER ' || r.trigger_name;
  DBMS_OUTPUT.PUT_LINE('Dropped old trigger ' || r.trigger_name);
END LOOP;
END;
/

-- ============================================================
-- 0.1  The audit table ENROLLMENT_AUDIT and its sequence
--      Rule applied: R7 (every change of ENROLLMENTS is recorded)
-- ============================================================
BEGIN
EXECUTE IMMEDIATE 'DROP TABLE enrollment_audit PURGE';
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE != -942 THEN   -- -942 = table does not exist
RAISE;
END IF;
END;
/

BEGIN
EXECUTE IMMEDIATE 'DROP SEQUENCE enrollment_audit_seq';
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE != -2289 THEN  -- -2289 = sequence does not exist
RAISE;
END IF;
END;
/

-- The data types of the old/new columns are the same as in ENROLLMENTS
-- (status VARCHAR2(20), score NUMBER(5,2), grade VARCHAR2(2)).
-- There is no foreign key: the audit row of a DELETE must stay after
-- the enrollment is gone.
CREATE TABLE enrollment_audit (
audit_id NUMBER PRIMARY KEY,
enrollment_id NUMBER,
student_id NUMBER,
course_id NUMBER,
action  CHAR(1) NOT NULL,
old_status VARCHAR2(20),
new_status VARCHAR2(20),
old_score NUMBER(5,2),
new_score NUMBER(5,2),
old_grade VARCHAR2(2),
new_grade VARCHAR2(2),
changed_by VARCHAR2(30) DEFAULT USER,
changed_at TIMESTAMP DEFAULT SYSTIMESTAMP,
CONSTRAINT chk_enrollment_audit_action CHECK (action IN ('I', 'U', 'D'))
);

CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1;

DESC enrollment_audit;

-- ============================================================
-- 0.1b  Check of the Assignment 5 packages that this project reuses
--       (all of them must be VALID before the triggers are created)
-- ============================================================
COLUMN object_name FORMAT A25
COLUMN object_type FORMAT A15
COLUMN status FORMAT A8

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
AND object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY object_name, object_type;

-- ============================================================
-- 0.2  SQL baseline: how clean is the data BEFORE any trigger exists?
--      The three queries are run again at the end of the project
--      (script 07). "13 rows selected" / "no rows selected" at the
--      bottom of each result is the number of rows to record.
-- ============================================================
COLUMN student_name FORMAT A20
COLUMN course_code FORMAT A11
COLUMN first_name FORMAT A12
COLUMN last_name FORMAT A12
COLUMN email FORMAT A28

-- ------------------------------------------------------------
-- Baseline 1: Grade mismatches
-- Every graded enrollment whose stored grade is not the grade that
-- rule R5 gives for its score. The correct grade is calculated with
-- a CASE expression (90 A, 80 B, 70 C, 60 D, below 60 F). A graded
-- enrollment with no stored grade is also a mismatch.
-- ------------------------------------------------------------
SELECT e.enrollment_id, s.first_name || ' ' || s.last_name   AS student_name,
c.course_code, e.score, e.grade                              AS stored_grade,
CASE
WHEN e.score >= 90 THEN 'A'
WHEN e.score >= 80 THEN 'B'
WHEN e.score >= 70 THEN 'C'
WHEN e.score >= 60 THEN 'D'
ELSE 'F'
END AS correct_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses  c ON c.course_id  = e.course_id
WHERE e.score IS NOT NULL
AND (e.grade IS NULL
OR e.grade <> CASE
WHEN e.score >= 90 THEN 'A'
WHEN e.score >= 80 THEN 'B'
WHEN e.score >= 70 THEN 'C'
WHEN e.score >= 60 THEN 'D'
ELSE 'F'
END)
ORDER BY e.enrollment_id;

-- ------------------------------------------------------------
-- Baseline 2: Capacity check
-- Every course whose number of Active enrollments is greater than
-- max_students (GROUP BY and HAVING). An empty result is a valid
-- answer: it means no course is over its capacity.
-- ------------------------------------------------------------
SELECT c.course_code,
c.max_students,
COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- ------------------------------------------------------------
-- Baseline 3: Formatting check
-- Every student whose e-mail is not in lower case, or whose first
-- or last name is not in proper case (compared with LOWER and
-- INITCAP). An empty result means all the stored values are clean.
-- ------------------------------------------------------------
SELECT student_id, first_name,
last_name, email
FROM students
WHERE email <> LOWER(email)
OR first_name <> INITCAP(first_name)
OR last_name  <> INITCAP(last_name)
ORDER BY student_id;

-- ------------------------------------------------------------
-- Information: triggers that exist in my schema before this project
-- ------------------------------------------------------------
SELECT COUNT(*) AS triggers_before_project
FROM user_triggers;
