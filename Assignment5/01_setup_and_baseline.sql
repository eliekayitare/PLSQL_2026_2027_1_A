set serveroutput on size unlimited

declare
  v_count number;
begin
  select count(*)
    into v_count
    from user_tables
   where table_name = 'REGISTRAR_LOG';

  if v_count = 0 then
    execute immediate q'[
      create table registrar_log (
        log_id     number        primary key,
        action     varchar2(30)  not null,
        student_id number,
        course_id  number,
        details    varchar2(400),
        logged_by  varchar2(30)  default user,
        logged_at  date          default sysdate,
        constraint chk_registrar_log_action
          check (action in ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                            'SCORE_REJECTED', 'GPA_UPDATE'))
      )]';
    dbms_output.put_line('REGISTRAR_LOG created.');
  else
    dbms_output.put_line('REGISTRAR_LOG already exists, kept as is.');
  end if;

  select count(*)
    into v_count
    from user_sequences
   where sequence_name = 'REGISTRAR_LOG_SEQ';

  if v_count = 0 then
    execute immediate 'create sequence registrar_log_seq start with 1 increment by 1';
    dbms_output.put_line('REGISTRAR_LOG_SEQ created.');
  else
    dbms_output.put_line('REGISTRAR_LOG_SEQ already exists, kept as is.');
  end if;
end;
/

select column_name, data_type, data_length, nullable, data_default
  from user_tab_columns
 where table_name = 'REGISTRAR_LOG'
 order by column_id;

select s.student_id,
       s.first_name || ' ' || s.last_name        as full_name,
       count(e.enrollment_id)                    as active_enrollments,
       nvl(sum(c.credits), 0)                    as total_credits,
       nvl(sum(c.credits), 0) * 150000           as tuition_rwf
  from students s
  left join enrollments e
         on e.student_id = s.student_id
        and e.status     = 'Active'
  left join courses c
         on c.course_id  = e.course_id
 where s.student_id between 1001 and 1010
 group by s.student_id, s.first_name, s.last_name
 order by s.student_id;

select c.course_code,
       count(case when e.score >= 90                    then 1 end) as a_count,
       count(case when e.score >= 80 and e.score < 90   then 1 end) as b_count,
       count(case when e.score >= 70 and e.score < 80   then 1 end) as c_count,
       count(case when e.score >= 60 and e.score < 70   then 1 end) as d_count,
       count(case when e.score <  60                    then 1 end) as f_count,
       count(case when e.enrollment_id is not null
                   and e.score is null                  then 1 end) as ungraded
  from courses c
  left join enrollments e
         on e.course_id = c.course_id
 where c.department = 'Computer Science'
 group by c.course_code
 order by c.course_code;

select object_name, object_type, status, last_ddl_time
  from user_objects
 where object_type in ('FUNCTION', 'PROCEDURE')
 order by object_type, object_name;
