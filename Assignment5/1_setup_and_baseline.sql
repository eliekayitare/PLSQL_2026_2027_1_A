----Phase 0: Setup and SQL Baseline 
--0.2:SQL baseline (recap of SQL)
----tuittion baseline
select s.student_id, s.first_name,s.last_name,count(enrollment_id)as enrollmen_count,nvl(
sum(c.credits),0)as total_credits
,nvl(sum(c.credits)*150000,0)as tuition from students s left join enrollments e on e.student_id=s.student_id
 and e.status='Active' left join courses c on c.course_id=e.course_id 
 where s.student_id between 1001 and 1010 group by s.student_id, s.first_name,s.last_name
 order by s.student_id;
 
-----Grade distribution

SELECT
    c.course_code,
    SUM(CASE
        WHEN e.score >= 90 THEN 1
        ELSE 0
    END) AS grade_A,
    SUM(CASE
        WHEN e.score >= 80 AND e.score < 90 THEN 1
        ELSE 0
    END) AS grade_B,
    SUM(CASE
        WHEN e.score >= 70 AND e.score < 80 THEN 1
        ELSE 0
    END) AS grade_C,

    SUM(CASE
        WHEN e.score >= 60 AND e.score < 70 THEN 1
        ELSE 0
    END) AS grade_D,

    SUM(CASE
        WHEN e.score < 60 THEN 1
        ELSE 0
    END) AS grade_F,
    SUM(CASE
        WHEN e.score IS NULL THEN 1
        ELSE 0
        END) AS ungraded
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
WHERE c.department = 'Computer Science'
GROUP BY c.course_code ORDER BY c.course_code;

----Current objects
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;