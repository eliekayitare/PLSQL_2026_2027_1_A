
-- Phase 0: Setup and SQL Baseline (10 pts)
CREATE TABLE REGISTRAR__LOG (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action CHECK (
        action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')
    )
);

CREATE SEQUENCE REGISTRAR_LOG_SEQ START WITH 1;

SELECT 
    c.course_code, 
    c.course_name, 
    c.max_students, 
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left,
    ROUND((COUNT(CASE WHEN e.status = 'Active' THEN 1 END) / c.max_students) * 100, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;

SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    s.gpa AS stored_gpa,
    NVL(LEAST(ROUND((SELECT AVG(score) FROM enrollments WHERE student_id = s.student_id AND score IS NOT NULL) / 25, 2), 4), 0) AS calculated_gpa
FROM students s
WHERE ABS(s.gpa - NVL(LEAST(ROUND((SELECT AVG(score) FROM enrollments WHERE student_id = s.student_id AND score IS NOT NULL) / 25, 2), 4), 0)) > 0.5;

SELECT 
    s.student_id,
    s.first_name,
    s.last_name,
    (SELECT COUNT(*) 
     FROM enrollments e2 
     WHERE e2.student_id = s.student_id AND e2.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1 
    FROM enrollments e 
    WHERE e.student_id = s.student_id AND e.score IS NULL
);

