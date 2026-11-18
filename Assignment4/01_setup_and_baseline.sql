-- ===========================================
-- PHASE 0: Setup and SQL Baseline
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

-- 0.1 The log table. The CHECK constraint limits action to the five
-- values the module is allowed to write.
CREATE TABLE registrar_log (
  log_id     NUMBER PRIMARY KEY,
  action     VARCHAR2(30) NOT NULL
             CONSTRAINT chk_registrar_log_action
             CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                               'SCORE_REJECTED', 'GPA_UPDATE')),
  student_id NUMBER,
  course_id  NUMBER,
  details    VARCHAR2(400),
  logged_by  VARCHAR2(30) DEFAULT USER,
  logged_at  DATE DEFAULT SYSDATE
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- 0.2 SQL baseline: three snapshots of the data before the module
-- exists, to compare with the module's results later.

-- Baseline 1: capacity overview. The Active filter is in the ON clause
-- (not WHERE) so courses with no Active enrollments still appear.
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id) AS seats_left,
       ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
                       AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;

-- Baseline 2: GPA check. Rule R7 gives average graded score / 25,
-- rounded to 2 places and never above 4.00. Students whose stored GPA
-- is more than 0.5 away from that value are listed side by side.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa AS stored_gpa,
       LEAST(ROUND(AVG(e.score) / 25, 2), 4) AS calculated_gpa
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4)) > 0.5
ORDER BY s.student_id;

-- Baseline 3: waiting for grades. EXISTS finds students with at least
-- one enrollment without a score, and a subquery counts them (no join,
-- as the task requires).
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*)
        FROM enrollments e2
        WHERE e2.student_id = s.student_id
        AND   e2.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
              AND   e.score IS NULL)
ORDER BY s.student_id;