-- ===========================================
-- Script : 01_setup_and_baseline.sql
-- Purpose : phase 0 - log table creation and sql baseline queries
-- Auca - INSY 8311 Assignment 4
-- ===========================================

-------
create sequence registrar_log_seq
start with 1
increment by 1;
---------
create table registrar_log (
    log_id number primary key,
    action varchar2(30) not null check (action in ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')),
    student_id number,
    course_id number,
    details varchar2(400),
    logged_by varchar2(30) default user,
    logged_at date default sysdate
);

-- ===========================================
-- 3. SQL baseline queries (part 0.2)
-- ===========================================

-- a. Viewing the capacity for every course
select 
    c.course_code,
    c.course_name,
    c.max_students,
    nvl(e.active_count, 0) as active_enrollments,
    c.max_students - nvl(e.active_count, 0) as seats_left,
    round((nvl(e.active_count, 0) / c.max_students) * 100, 1) as fill_rate_pct
from courses c
left join (
    select course_id, count(*) as active_count
    from enrollments
    where status = 'Active'
    group by course_id
) e on c.course_id = e.course_id
order by fill_rate_pct desc;

-- b. To check the GPA of students whose GPA differs by more than 0.5
select 
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa as stored_gpa,
    round(least(nvl(g.avg_score, 0) / 25, 4.00), 2) as calculated_gpa
from students s
join (
    select student_id, avg(score) as avg_score
    from enrollments
    where score is not null
    group by student_id
) g on s.student_id = g.student_id
where abs(s.gpa - round(least(g.avg_score / 25, 4.00), 2)) > 0.5;

-- c. Checking students with at least one ungraded course using exists
select 
    s.student_id,
    s.first_name,
    s.last_name,
    (
        select count(*) 
        from enrollments e 
        where e.student_id = s.student_id 
          and e.score is null
    ) as ungraded_count
from students s
where exists (
    select 1 
    from enrollments e 
    where e.student_id = s.student_id 
      and e.score is null
);