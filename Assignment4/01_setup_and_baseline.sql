-- =====================================================================
-- Assignment 4
-- GAJU Belyse | ID: 28915
-- =====================================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- Drop the log table and sequence if they are already there so I can
-- re-run this script without hitting an "object already exists" error.
-- On a clean schema, the error handler simply ignores the missing object.
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

-- Audit table for enrollments, rejections, score changes, and GPA updates.
-- logged_by and logged_at default to the current user and timestamp.
CREATE TABLE registrar_log (
    log_id      NUMBER          CONSTRAINT pk_registrar_log PRIMARY KEY,
    action      VARCHAR2(30)    NOT NULL
                CONSTRAINT ck_registrar_log_action
                CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                                  'SCORE_REJECTED', 'GPA_UPDATE')),
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30)    DEFAULT USER,
    logged_at   DATE            DEFAULT SYSDATE
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE;

-- Verify the structure of REGISTRAR_LOG
SELECT column_name, data_type, data_length, nullable, data_default
FROM   user_tab_columns
WHERE  table_name = 'REGISTRAR_LOG'
ORDER  BY column_id;

-- ---------------------------------------------------------------------
-- 0.2  SQL baseline queries
-- ---------------------------------------------------------------------
-- Using a LEFT JOIN keeps courses that have zero enrollments.
-- Checking e.status = 'Active' inside the ON clause preserves the outer join;
-- moving it to WHERE would filter out courses with no active students.

SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id) AS seats_left,
       ROUND(COUNT(e.enrollment_id) * 100
             / NULLIF(c.max_students, 0), 1) AS fill_rate_pct
FROM   courses c
       LEFT JOIN enrollments e
              ON e.course_id = c.course_id
             AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER  BY fill_rate_pct DESC NULLS LAST, c.course_code;

-- R7 GPA is average graded score / 25, rounded to 2 decimals and capped at 4.
-- Grouping on graded rows naturally limits results to students with at least one score.

SELECT s.student_id,
       s.first_name || ' ' || s.last_name        AS student_name,
       s.gpa                                     AS stored_gpa,
       r.r7_gpa                                  AS r7_gpa,
       ROUND(ABS(s.gpa - r.r7_gpa), 2)           AS difference
FROM   students s
       JOIN (SELECT student_id,
                    LEAST(ROUND(ROUND(AVG(score), 2) / 25, 2), 4) AS r7_gpa
             FROM   enrollments
             WHERE  score IS NOT NULL
             GROUP  BY student_id) r
         ON r.student_id = s.student_id
WHERE  ABS(s.gpa - r.r7_gpa) > 0.5
ORDER  BY difference DESC, s.student_id;

-- EXISTS identifies students with ungraded work, and the scalar subquery
-- counts how many ungraded enrollments each one has.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name        AS student_name,
       (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.student_id = s.student_id
        AND    e.score IS NULL)                  AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER  BY s.student_id;