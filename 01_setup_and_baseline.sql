-- ===========================================
-- SCRIPT : 01_setup_and_baseline.sql
-- Phase 0: Setup and SQL baseline
-- Rules  : R8 (log table)
-- Author : [IRAKOZE Nicole Promesse] | ID: [29185]
-- ===========================================

-- ---------- 0.1 The log table ----------
CREATE TABLE registrar_log (
  log_id      NUMBER PRIMARY KEY,
  action      VARCHAR2(30) NOT NULL,
  student_id  NUMBER,
  course_id   NUMBER,
  details     VARCHAR2(400),
  logged_by   VARCHAR2(30) DEFAULT USER,
  logged_at   DATE DEFAULT SYSDATE,
  CONSTRAINT chk_log_action CHECK (action IN
    ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1;

-- ---------- 0.2a Capacity overview ----------
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                  AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                 AS seats_left,
       ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1) AS fill_rate_pct
FROM   courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
      AND e.status = 'Active'
GROUP BY c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;

-- ---------- 0.2b GPA check ----------
SELECT s.student_id,
       s.first_name,
       s.last_name,
       s.gpa                                  AS stored_gpa,
       LEAST(ROUND(AVG(e.score) / 25, 2), 4)  AS calculated_gpa
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4)) > 0.5;

-- ---------- 0.2c Waiting for grades (EXISTS, no join) ----------
SELECT s.student_id,
       s.first_name,
       s.last_name,
       (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.student_id = s.student_id
        AND    e.score IS NULL) AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL);