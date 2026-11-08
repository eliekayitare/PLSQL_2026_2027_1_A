set serveroutput on size unlimited

-- 0.1 log table and sequence
create table registrar_log (
  log_id     number primary key,
  action     varchar2(30) not null,
  student_id number,
  course_id  number,
  details    varchar2(400),
  logged_by  varchar2(30) default user,
  logged_at  date default sysdate,
  constraint chk_registrar_log_action
    check (action in ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);

create sequence registrar_log_seq start with 1 increment by 1;

-- 0.2 capacity overview (status filter in the on clause so empty courses still show)
select c.course_code,
       c.course_name,
       c.max_students,
       count(e.enrollment_id)                                   as active_enrollments,
       c.max_students - count(e.enrollment_id)                  as seats_left,
       round(count(e.enrollment_id) / c.max_students * 100, 1)  as fill_rate_pct
from courses c
left join enrollments e
       on e.course_id = c.course_id
      and e.status = 'Active'
group by c.course_code, c.course_name, c.max_students
order by fill_rate_pct desc;

-- 0.2 gpa check (R7 gpa per student from the inline view)
select s.student_id,
       s.first_name || ' ' || s.last_name as student_name,
       s.gpa                              as stored_gpa,
       g.calc_gpa                         as r7_gpa
from students s
inner join (
  select student_id,
         round(least(avg(score) / 25, 4), 2) as calc_gpa
  from enrollments
  where score is not null
  group by student_id
) g on g.student_id = s.student_id
where abs(s.gpa - g.calc_gpa) > 0.5
order by s.student_id;

-- 0.2 waiting for grades (exists and a scalar subquery, no join)
select s.student_id,
       s.first_name || ' ' || s.last_name as student_name,
       (select count(*)
          from enrollments e2
         where e2.student_id = s.student_id
           and e2.score is null)          as ungraded_courses
from students s
where exists (select 1
                from enrollments e
               where e.student_id = s.student_id
                 and e.score is null)
order by s.student_id;