-- INSY 8311 - Assignment 4: Registrar Module
-- Phase 0: Setup and SQL baseline
-- Author: Rugema Bill Gates | ID: 28293

set serveroutput on;

-- 0.1 log table
-- the check constraint only allows the 5 actions from the task
create table registrar_log (
  log_id number primary key,
  action varchar2(30) not null,
  student_id number,
  course_id number,
  details varchar2(400),
  logged_by varchar2(30) default user,
  logged_at date default sysdate,
  constraint chk_registrar_log_action
    check (action in ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE'))
);

create sequence registrar_log_seq start with 1 increment by 1;


-- 0.2 baseline queries (keep the output to compare later)

-- capacity overview
-- the Active condition is in the ON part, if it was in WHERE the courses
-- with no enrollments would disappear
select c.course_code,
       c.course_name,
       c.max_students,
       count(e.enrollment_id) as active_enrollments,
       c.max_students - count(e.enrollment_id) as seats_left,
       round(count(e.enrollment_id) / c.max_students * 100, 1) as fill_rate_pct
from courses c
left join enrollments e on e.course_id = c.course_id and e.status = 'Active'
group by c.course_id, c.course_code, c.course_name, c.max_students
order by fill_rate_pct desc;


-- gpa check
-- r7 gpa = average score / 25 rounded to 2 decimals
select s.student_id,
       s.first_name || ' ' || s.last_name as student_name,
       s.gpa as stored_gpa,
       round(round(avg(e.score), 2) / 25, 2) as r7_gpa
from students s
join enrollments e on e.student_id = s.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name, s.gpa
having abs(s.gpa - round(round(avg(e.score), 2) / 25, 2)) > 0.5
order by s.student_id;


-- waiting for grades
-- exists to find them, subquery to count (no join like the task says)
select s.student_id,
       s.first_name || ' ' || s.last_name as student_name,
       (select count(*) from enrollments e2
        where e2.student_id = s.student_id and e2.score is null) as ungraded_courses
from students s
where exists (select 1 from enrollments e
              where e.student_id = s.student_id and e.score is null)
order by s.student_id;
