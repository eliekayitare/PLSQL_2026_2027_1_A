--Phase 0: Setup and Sql Baseline

--==================
--0.1 The log table
--==================

--Sequence Starting at 1 
CREATE SEQUENCE registrar_log_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;
    
--REGISTRAR_LOG table
CREATE TABLE registrar_log(
    log_id number primary key,
    action varchar2(30) NOT NULL CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')),
    student_id number,
    course_id number,
    details varchar2(400),
    logged_by varchar2(30) default USER,
    logged_at date default SYSDATE
);

--=============================
--0.2 Sql Baseline(Recap of sql)
--==============================

--Capacity Overview

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left,
    ROUND((COUNT(e.enrollment_id) / c.max_students) * 100, 1) AS fill_rate_pct
FROM 
    courses c
    LEFT JOIN enrollments e 
        ON c.course_id = e.course_id 
       AND e.status = 'Active'
GROUP BY 
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY 
    fill_rate_pct DESC;

--Gpa Check

SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    s.gpa AS stored_gpa,
    LEAST(4.00, ROUND(AVG(e.score) / 25, 2)) AS calculated_gpa,
    ROUND(ABS(s.gpa - LEAST(4.00, ROUND(AVG(e.score) / 25, 2))), 2) AS Gpa_Difference
FROM 
    students s
    JOIN enrollments e 
        ON s.student_id = e.student_id
WHERE 
    e.score IS NOT NULL
GROUP BY 
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING 
    ABS(s.gpa - LEAST(4.00, ROUND(AVG(e.score) / 25, 2))) > 0.5
ORDER BY 
    gpa_difference DESC;

--Waiting For Grades

SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    (
        SELECT COUNT(*)
        FROM enrollments e
        WHERE e.student_id = s.student_id
          AND e.score IS NULL
    ) AS ungraded_courses_count
FROM 
    students s
WHERE 
    EXISTS (
        SELECT 1
        FROM enrollments e
        WHERE e.student_id = s.student_id
          AND e.score IS NULL
    )
ORDER BY 
    ungraded_courses_count DESC,
    s.student_id ASC;
    
