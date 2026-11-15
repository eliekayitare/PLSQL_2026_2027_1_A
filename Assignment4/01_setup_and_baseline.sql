-- ===========================================
-- PHASE 0: 
-- ===========================================

-- 0.1 The Log Table
CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,
    CONSTRAINT chk_action CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- 0.2 Baseline Queries
-- 1. Capacity Overview
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments,
       (c.max_students - COUNT(e.enrollment_id)) AS seats_left,
       ROUND((COUNT(e.enrollment_id) / c.max_students) * 100, 1) AS fill_rate_pct
FROM   courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id AND e.status = 'Active'
GROUP BY c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;

-- 2. GPA Check 
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa AS stored_gpa,
       ROUND(LEAST(4.00, AVG(e.score) / 25), 2) AS calculated_gpa
FROM   students s
JOIN   enrollments e ON s.student_id = e.student_id
WHERE  e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - ROUND(LEAST(4.00, AVG(e.score) / 25), 2)) > 0.5;

-- 3. Waiting for grades
SELECT s.student_id, 
       s.first_name || ' ' || s.last_name AS student_name
FROM   students s
WHERE  EXISTS (
    SELECT 1 
    FROM   enrollments e 
    WHERE  e.student_id = s.student_id AND e.score IS NULL
);