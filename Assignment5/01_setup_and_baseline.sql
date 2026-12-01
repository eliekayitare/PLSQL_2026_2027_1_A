-- ===========================================
-- script : setup_and_baseline
-- purpose : inspect registrar schema, constraints and baseline data
-- rules   : baseline for r1-r10
-- public  : sql queries and setup checks
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

set serveroutput on;
declare n number;
    begin
        select count(*)
        into n
        from user_tables
        where table_name='REGISTRAR_LOG';
        if n=0 then
            execute immediate q'[
            create table registrar_log(log_id number primary key, action varchar2(30) not null,
            student_id number, course_id number, details varchar2(400), logged_by varchar2(30) default user,
            logged_at date default sysdate, constraint ck_registrar_log_action check
            (action in ('enroll','enroll_rejected','score','score_rejected','gpa_update')))]'; end if;
            select count(*)
            into n
            from user_sequences
            where sequence_name='REGISTRAR_LOG_SEQ';
            if n=0 then
                execute immediate 'create sequence registrar_log_seq start with 1 increment by 1';
            end if;
    end;
/
select s.student_id,s.first_name||' '||s.last_name student_name,
count(case
when e.status='Active' then
e.enrollment_id end) active_enrollments,
nvl(sum(case
when e.status='Active' then
c.credits end),0) total_credits,
nvl(sum(case
when e.status='Active' then
c.credits end),0)*150000 tuition_rwf
from students s
left
join enrollments e
on e.student_id=s.student_id
left
join courses c
on c.course_id=e.course_id
where s.student_id between 1001 and 1010
group by s.student_id,s.first_name,s.last_name
order by s.student_id;

select c.course_code,
sum(case
when e.score>=90 then
1
else
    0 end) a,
    sum(case
when e.score>=80 and e.score<90 then
1
else
    0 end) b,
    sum(case
when e.score>=70 and e.score<80 then
1
else
    0 end) c,
    sum(case
when e.score>=60 and e.score<70 then
1
else
    0 end) d,
    sum(case
when e.score<60 then
1
else
    0 end) f,
    sum(case
when e.score is null then
1
else
    0 end) ungraded
    from courses c
    left
    join enrollments e
    on e.course_id=c.course_id and e.status='Active'
    where lower(c.department) in ('computer science','cs')
    group by c.course_id,c.course_code
    order by c.course_code;

    select object_name,object_type,status
    from user_objects
    where object_type in ('FUNCTION','PROCEDURE')
    order by object_type,object_name;
