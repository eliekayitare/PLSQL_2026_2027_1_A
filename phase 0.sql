-- author: justine umutoniwase | id: 28782

set serveroutput on



declare
    v_count number;
begin
    select count(*)
    into v_count
    from user_tables
    where table_name = 'ENROLLMENT_AUDIT';

    if v_count = 0 then
        execute immediate 'create table ENROLLMENT_AUDIT (
            audit_id      number primary key,
            enrollment_id number,
            student_id    number,
            course_id     number,
            action        char(1) not null,
            old_status    varchar2(20),
            new_status    varchar2(20),
            old_score     number,
            new_score     number,
            old_grade     varchar2(2),
            new_grade     varchar2(2),
            changed_by    varchar2(30) default user,
            changed_at    timestamp default systimestamp,
            constraint chk_enrollment_audit_action check (action in (''I'', ''U'', ''D''))
        )';
        dbms_output.put_line('ENROLLMENT_AUDIT created');
    else
        dbms_output.put_line('ENROLLMENT_AUDIT already exists, kept');
    end if;

    select count(*)
    into v_count
    from user_sequences
    where sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    if v_count = 0 then
        execute immediate 'create sequence ENROLLMENT_AUDIT_SEQ start with 1 increment by 1';
        dbms_output.put_line('ENROLLMENT_AUDIT_SEQ created');
    else
        dbms_output.put_line('ENROLLMENT_AUDIT_SEQ already exists, kept');
    end if;
end;
/

select column_name, data_type, data_length, nullable, data_default
from user_tab_columns
where table_name = 'ENROLLMENT_AUDIT'
order by column_id;

select *
from (select e.enrollment_id,
             s.first_name || ' ' || s.last_name as student_name,
             c.course_code,
             e.score,
             e.grade as stored_grade,
             case
                 when e.score >= 90 then 'A'
                 when e.score >= 80 then 'B'
                 when e.score >= 70 then 'C'
                 when e.score >= 60 then 'D'
                 else 'F'
             end as correct_grade
      from ENROLLMENTS e
      join STUDENTS s
          on s.student_id = e.student_id
      join COURSES c
          on c.course_id = e.course_id
      where e.score is not null)
where stored_grade is null
or stored_grade <> correct_grade
order by enrollment_id;

select c.course_id,
       c.course_code,
       c.max_students,
       count(*) as active_enrollments
from COURSES c
join ENROLLMENTS e
    on e.course_id = c.course_id
    and e.status = 'Active'
group by c.course_id, c.course_code, c.max_students
having count(*) > c.max_students
order by c.course_code;

select student_id, first_name, last_name, email
from STUDENTS
where email <> lower(email)
or first_name <> initcap(first_name)
or last_name <> initcap(last_name)
order by student_id;
