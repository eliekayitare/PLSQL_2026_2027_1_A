-- author: justine umutoniwase | id: 28782

set serveroutput on

column trigger_name format a32
column table_name format a12
column triggering_event format a28
column object_name format a32

variable v_audit_before number

select trigger_name, table_name, trigger_type, triggering_event, status
from user_triggers
order by table_name, trigger_name;

alter trigger trg_enrollments_audit disable;

select trigger_name, status
from user_triggers
where trigger_name = 'TRG_ENROLLMENTS_AUDIT';

begin
    select count(*)
    into :v_audit_before
    from ENROLLMENT_AUDIT;
end;
/

update ENROLLMENTS
set score = score
where enrollment_id = 1;

select :v_audit_before as audit_rows_before,
       (select count(*) from ENROLLMENT_AUDIT) as audit_rows_after,
       (select count(*) from ENROLLMENT_AUDIT) - :v_audit_before as new_audit_rows
from dual;

rollback;

alter trigger trg_enrollments_audit enable;

select t.trigger_name,
       t.table_name,
       t.status as enabled_status,
       o.status as valid_status
from user_triggers t
join user_objects o
    on o.object_name = t.trigger_name
    and o.object_type = 'TRIGGER'
order by t.table_name, t.trigger_name;

select object_name, object_type, status
from user_objects
where object_name in ('TRG_SUPPORT_PKG', 'REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
order by object_name, object_type;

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
