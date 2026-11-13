-- phase 1: setup and sql baseline

create table registrar_log (
    log_id     number primary key,
    action     varchar2(30) not null,
    student_id number,
    course_id  number,
    details    varchar2(400),
    logged_by  varchar2(30) default user,
    logged_at  date default sysdate,
    constraint ck_registrar_log_action check
      (action in ('enroll','enroll_rejected','score','score_rejected','gpa_update'))
);

create sequence registrar_log_seq start with 1 increment by 1;

-- 1.2(a) capacity overview. left join ensures empty courses are included.
select c.course_code,
       c.course_name,
       c.max_students,
       count(case when e.status = 'Active' then e.enrollment_id end) as active_enrollments,
       c.max_students - count(case when e.status = 'Active' then e.enrollment_id end) as seats_left,
       round(100 * count(case when e.status = 'Active' then e.enrollment_id end)
                   / nullif(c.max_students, 0), 1) as fill_rate_percent
from courses c
left join enrollments e on e.course_id = c.course_id
group by c.course_id, c.course_code, c.course_name, c.max_students
order by fill_rate_percent desc nulls last, c.course_code;

-- 1.2(b) stored gpa versus the gpa implied by graded scores (r7).
select s.student_id,
       s.first_name || ' ' || s.last_name as student_name,
       s.gpa as stored_gpa,
       least(4.00, round(avg(e.score) / 25, 2)) as calculated_gpa
from students s
join enrollments e on e.student_id = s.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name, s.gpa
having abs(s.gpa - least(4.00, round(avg(e.score) / 25, 2))) > 0.5
order by s.student_id;

-- 1.2(c) students with at least one enrollment without a score; uses exists.
select s.student_id,
       s.first_name,
       s.last_name,
       (select count(*)
          from enrollments e
         where e.student_id = s.student_id
           and e.score is null) as ungraded_courses
from students s
where exists (select 1
                from enrollments e
               where e.student_id = s.student_id
                 and e.score is null)
order by s.student_id;
