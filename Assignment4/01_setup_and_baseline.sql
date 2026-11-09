
----Phase 0: Setup and SQL Baseline
--0.1
create table REGISTRAR_LOG(log_id number primary key,action varchar2(30) not null,student_id number,
course_id number,details varchar2(400),   logged_by   VARCHAR2(30)    DEFAULT USER,
logged_at   DATE       DEFAULT SYSDATE,CONSTRAINT registrar_log_action CHECK (
action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE','SCORE_REJECTED', 'GPA_UPDATE')));

create sequence REGISTRAR_LOG_seq start with 1 increment by 1; 

---0.2
--A
select c.course_code,c.course_name,c.max_students,count(e.enrollment_id)as active_enrollment,c.max_students-count(
e.enrollment_id) as seats_left,round(count(e.enrollment_id)/nvl(c.max_students,0)*100,1)as fill_rate_pct 
from courses c left join  enrollments e on c.course_id=e.course_id where e.status='Active' 
group by c.course_code,c.course_name,c.max_students order by fill_rate_pct desc;

---B
SELECT
s.student_id, s.first_name, s.last_name,s.gpa AS stored_gpa,
    LEAST(ROUND(AVG(e.score) / 25, 2), 4) AS calculated_gpa,
    ABS(NVL(s.gpa, 0) - LEAST(ROUND(AVG(e.score) / 25, 2), 4)) AS difference
FROM students s
JOIN enrollments e
ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
 s.student_id, s.first_name, s.last_name,s.gpa
HAVING
    COUNT(e.score) >= 1
    AND ABS(NVL(s.gpa, 0) - LEAST(ROUND(AVG(e.score) / 25, 2), 4)) > 0.5
ORDER BY difference DESC;

----C
SELECT s.student_id, s.first_name,s.last_name,
(SELECT COUNT(*)FROM enrollments e WHERE e.student_id = s.student_id
 AND e.score IS NULL) AS ungraded_courses
FROM students s
WHERE s.student_id IN (SELECT student_id FROM enrollments
WHERE score IS NULL)
ORDER BY student_id asc;
