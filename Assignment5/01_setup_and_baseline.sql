declare
    v_seq_cnt number;
    v_tbl_cnt number;
begin
    select count(*) into v_seq_cnt
    from user_sequences
    where sequence_name = 'REGISTRAR_LOG_SEQ';

    if v_seq_cnt = 0 then
        execute immediate '
            create sequence registrar_log_seq
            start with 1
            increment by 1';
    end if;

    select count(*) into v_tbl_cnt
    from user_tables
    where table_name = 'REGISTRAR_LOG';

    if v_tbl_cnt = 0 then
        execute immediate '
            create table registrar_log (
                log_id number primary key,
                action varchar2(30) not null check (action in (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE'')),
                student_id number,
                course_id number,
                details varchar2(400),
                logged_by varchar2(30) default user,
                logged_at date default sysdate
            )';
    end if;
end;
/

select
    s.student_id,
    s.first_name || ' ' || s.last_name as full_name,
    nvl(e.active_courses, 0) as active_enrollments,
    nvl(e.total_credits, 0) as total_credits,
    nvl(e.total_credits, 0) * 150000 as tuition_rwf
from students s
left join (
    select
        en.student_id,
        count(*) as active_courses,
        sum(c.credits) as total_credits
    from enrollments en
    join courses c on en.course_id = c.course_id
    where en.status = 'Active'
    group by en.student_id
) e on s.student_id = e.student_id
where s.student_id between 1001 and 1010
order by s.student_id;

select
    c.course_code,
    count(case when e.score >= 90 then 1 end) as a_count,
    count(case when e.score >= 80 and e.score < 90 then 1 end) as b_count,
    count(case when e.score >= 70 and e.score < 80 then 1 end) as c_count,
    count(case when e.score >= 60 and e.score < 70 then 1 end) as d_count,
    count(case when e.score is not null and e.score < 60 then 1 end) as f_count,
    count(case when e.score is null then 1 end) as ungraded_count
from courses c
left join enrollments e on c.course_id = e.course_id
where c.department = 'Computer Science'
group by c.course_code, c.course_id
order by c.course_code;

select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;