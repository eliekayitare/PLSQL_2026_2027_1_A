-- =====================================================================
-- INSY 8311 - Assignment 4 : AUCA Registrar Module
-- Script  : 01_setup_and_baseline.sql   (Phase 0)
-- Author  : Umubyeyi Alida | ID: 26459

-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 0.1  The log table and its sequence
-- ---------------------------------------------------------------------
-- (Optional) makes the script re-runnable: drop the objects if they
-- already exist. ORA-00942 / ORA-02289 = "does not exist" -> ignored.
BEGIN
   EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
   WHEN OTHERS THEN
      IF SQLCODE != -942 THEN RAISE; END IF;
END;
/
BEGIN
   EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
   WHEN OTHERS THEN
      IF SQLCODE != -2289 THEN RAISE; END IF;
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

-- Quick check of the new table's structure
DESC registrar_log

-- ---------------------------------------------------------------------
-- 0.2  SQL baseline (snapshot BEFORE the module exists)
-- ---------------------------------------------------------------------

-- (a) Capacity overview
--     Every course appears (LEFT JOIN); only Active enrollments count.
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                   AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                  AS seats_left,
       ROUND(COUNT(e.enrollment_id) * 100 / c.max_students, 1)  AS fill_rate_pct
FROM   courses c
       LEFT JOIN enrollments e
              ON  e.course_id = c.course_id
              AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER  BY fill_rate_pct DESC, c.course_code;

-- (b) GPA check
--     R7 GPA = LEAST(ROUND(ROUND(AVG(score),2) / 25, 2), 4) over graded rows.
--     Only students whose stored GPA differs from it by more than 0.5.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name   AS student_name,
       s.gpa                                AS stored_gpa,
       r.r7_gpa                             AS r7_gpa,
       ABS(s.gpa - r.r7_gpa)                AS difference
FROM   students s
       JOIN (SELECT student_id,
                    LEAST(ROUND(ROUND(AVG(score), 2) / 25, 2), 4) AS r7_gpa
             FROM   enrollments
             WHERE  score IS NOT NULL
             GROUP  BY student_id) r
         ON r.student_id = s.student_id
WHERE  ABS(s.gpa - r.r7_gpa) > 0.5
ORDER  BY difference DESC, s.student_id;

-- (c) Waiting for grades  (subquery / EXISTS only, no join)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name   AS student_name,
       (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.student_id = s.student_id
        AND    e.score IS NULL)             AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER  BY s.student_id;