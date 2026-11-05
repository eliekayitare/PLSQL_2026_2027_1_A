-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4 (Project): The AUCA Registrar Module
-- Phase 0 : Setup and SQL Baseline (10 pts)
-- Script  : 01_setup_and_baseline.sql
-- Run as  : lecturer (XEPDB1)
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================

SET SERVEROUTPUT ON

-- ============================================================
-- 0.1  The log table REGISTRAR_LOG and its sequence
--      Rule applied: R8 (every action is logged)
-- ============================================================

-- this a safe re-run that drop the objects only if they already exist.
-- On a freshly installed database nothing is dropped and no error occurs.
BEGIN
EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
 WHEN OTHERS THEN
    IF SQLCODE != -942 THEN   -- -942 = table does not exist
        RAISE;
    END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
 WHEN OTHERS THEN
    IF SQLCODE != -2289 THEN  -- -2289 = sequence does not exist
      RAISE;
    END IF;
END;
/

CREATE TABLE registrar_log (
log_id NUMBER PRIMARY KEY,
action VARCHAR2(30) NOT NULL,
student_id NUMBER,
course_id NUMBER,
details VARCHAR2(400),
logged_by VARCHAR2(30) DEFAULT USER,
logged_at DATE DEFAULT SYSDATE,
CONSTRAINT chk_registrar_log_action
CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- Show the structure of the new table (for the report)
DESC registrar_log;

-- ============================================================
-- 0.2  SQL baseline (snapshot of the data BEFORE the module runs)
-- ============================================================

-- ------------------------------------------------------------
-- Query 1: Capacity overview
-- Every course, with its Active enrollments, seats left and
-- fill rate in percent (1 decimal), fullest course first.
-- LEFT JOIN keeps courses that have no enrollments (they show 0).
-- The 'Active' filter is in the ON clause so it does not remove
-- those courses.
-- ------------------------------------------------------------
SELECT c.course_code, c.course_name, c.max_students, COUNT(e.enrollment_id) AS active_enrollments, c.max_students - COUNT(e.enrollment_id) AS seats_left, ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1)  AS fill_rate_pct
FROM   courses c
LEFT JOIN enrollments e
ON  e.course_id = c.course_id
AND e.status  = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC, c.course_code;

-- ------------------------------------------------------------
-- Query 2: GPA check (rule R7)
-- R7 GPA = average of graded scores / 25, rounded to 2 decimals,
-- never above 4.00. Only students with at least one graded course
-- are compared. Show students whose stored GPA differs from the
-- R7 GPA by more than 0.5, both values side by side.
-- ------------------------------------------------------------
SELECT s.student_id, s.first_name, s.last_name, s.gpa AS stored_gpa, r7.r7_gpa AS r7_gpa, ABS(s.gpa - r7.r7_gpa) AS difference
FROM   students s
JOIN (SELECT student_id,
LEAST(ROUND(AVG(score) / 25, 2), 4) AS r7_gpa
FROM enrollments
WHERE  score IS NOT NULL
GROUP BY student_id) r7
ON r7.student_id = s.student_id
WHERE  ABS(s.gpa - r7.r7_gpa) > 0.5
ORDER BY difference DESC, s.student_id;

-- ------------------------------------------------------------
-- Query 3: Waiting for grades
-- Students with at least one enrollment without a score, and how
-- many ungraded courses they have. EXISTS decides who appears and
-- a scalar subquery counts the ungraded courses (no join used).
-- ------------------------------------------------------------
SELECT s.student_id, s.first_name, s.last_name, (SELECT COUNT(*)
FROM   enrollments e2
WHERE e2.student_id = s.student_id
AND e2.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (SELECT 1
FROM   enrollments e
WHERE  e.student_id = s.student_id
AND e.score IS NULL)
ORDER BY ungraded_courses DESC, s.student_id;
