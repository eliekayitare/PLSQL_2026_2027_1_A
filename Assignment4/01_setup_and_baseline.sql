-- phase 0 :setup and aql baseline
-- 1. create registrar_log table and seqence
--drop table registrar_log;
CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;
CREATE TABLE registrar_log (log_id NUMBER PRIMARY KEY, action VARCHAR2(30) NOT NULL CONSTRAINT
chk_registrar_action CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 
'GPA_UPDATE')), student_id NUMBER, course_id NUMBER, details VARCHAR2(400), logged_by VARCHAR2(30) 
DEFAULT USER, logged_at DATE DEFAULT SYSDATE);

-- 2) SQL Baseline
-- Query A: capacity overview (Order by fill rate descending)
SELECT  c.course_code, c.course_name, c.max_students, NVL(e.active_count, 0) AS active_enrollments,
(c.max_students - NVL(e.active_count, 0)) AS seats_left, 
ROUND ((NVL(e.active_count, 0) / c.max_students) * 100, 1) AS fill_rate_pct
FROM courses c LEFT JOIN (SELECT course_id, COUNT(*) AS active_count FROM
enrollments WHERE status = 'Active' GROUP BY course_id)e ON c.course_id = e.course_id
ORDER BY fill_rate_pct DESC;

--query b (gpa check)
-- check gpa for students who stored GPA differs by > 0.5 from calculated rule R7
-- we will run this against student average scores once calculations are set up
SELECT s.student_id, s.first_name, s.last_name, s.gpa AS stored_gpa, calc.calculated_gpa FROM students s JOIN 
(SELECT  student_id, ROUND(LEAST(4, avg(score) /25), 2) AS calculated_gpa FROM enrollments WHERE score IS NOT NULL
GROUP BY student_id) calc ON s.student_id = calc.student_id WHERE ABS(s.gpa - calc.calculated_gpa) > 0.5;

-- query c (waiting for grades)
-- students with at least one enrollment without a score)
SELECT s.student_id, s.first_name, s.last_name, (SELECT COUNT(*) FROM enrollments e
WHERE e.student_id = s.student_id AND e.score IS NULL) AS ungraded_count FROM students s
WHERE EXISTS (SELECT 1 FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NULL);
