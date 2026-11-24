-- ===========================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- Purpose : Phase 0 - log table, sequence and SQL baseline
-- Author  : Kelly Tuyisenge | ID: 28417
-- ===========================================
set serveroutput on;

-- 0.1 registrar_log and registrar_log_seq (kept if they already exist)
declare
    v_count number;
begin
    select count(*) into v_count
    from user_sequences
    where sequence_name = 'REGISTRAR_LOG_SEQ';

    if v_count = 0 then
        execute immediate 'create sequence registrar_log_seq start with 1 increment by 1';
        dbms_output.put_line('registrar_log_seq created');
    else
        dbms_output.put_line('registrar_log_seq already exists, kept');
    end if;

    select count(*) into v_count
    from user_tables
    where table_name = 'REGISTRAR_LOG';

    if v_count = 0 then
        execute immediate '
            create table registrar_log (
                log_id     number primary key,
                action     varchar2(30) not null
                           check (action in (''ENROLL'', ''ENROLL_REJECTED'',
                                             ''SCORE'', ''SCORE_REJECTED'',
                                             ''GPA_UPDATE'')),
                student_id number,
                course_id  number,
                details    varchar2(400),
                logged_by  varchar2(30) default user,
                logged_at  date default sysdate
            )';
        dbms_output.put_line('registrar_log created');
    else
        dbms_output.put_line('registrar_log already exists, kept');
    end if;
end;
/

-- 0.2 SQL baseline

-- (a) tuition baseline: students 1001 to 1010
-- the status filter sits in the join condition so students with no
-- active enrollments still appear, with 0 credits and 0 tuition
select s.student_id,
       s.first_name || ' ' || s.last_name as full_name,
       count(e.enrollment_id)             as active_enrollments,
       nvl(sum(c.credits), 0)             as total_credits,
       nvl(sum(c.credits), 0) * 150000    as tuition
from students s
left join enrollments e
       on e.student_id = s.student_id
      and e.status = 'Active'
left join courses c
       on c.course_id = e.course_id
where s.student_id between 1001 and 1010
group by s.student_id, s.first_name, s.last_name
order by s.student_id;

-- (b) grade distribution for Computer Science courses (R6, from the score)
select c.course_code,
       sum(case when e.score >= 90 then 1 else 0 end)                 as a_count,
       sum(case when e.score >= 80 and e.score < 90 then 1 else 0 end) as b_count,
       sum(case when e.score >= 70 and e.score < 80 then 1 else 0 end) as c_count,
       sum(case when e.score >= 60 and e.score < 70 then 1 else 0 end) as d_count,
       sum(case when e.score < 60 then 1 else 0 end)                  as f_count,
       sum(case when e.enrollment_id is not null
                 and e.score is null then 1 else 0 end)               as ungraded
from courses c
left join enrollments e
       on e.course_id = c.course_id
where upper(c.department) like 'COMPUTER%'
group by c.course_code
order by c.course_code;

-- (c) current functions and procedures (replaced by the packages later)
select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;
