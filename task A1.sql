-- ===========================================
-- TASK A1: SQL Recap - Top Students by Average Score
-- name: Umutoniwase Justine | ID: 28782
-- ===========================================
set serveroutput on
select s.first_name || ' ' || s.last_name as full_name,
       count(e.score) as graded_courses,
       round(avg(e.score), 1) as average_score,
       max(e.score) as highest_score,
       rank() over (order by avg(e.score) desc) as score_rank
from students s
join enrollments e on e.student_id = s.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
having avg(e.score) >= 85
order by score_rank, full_name;