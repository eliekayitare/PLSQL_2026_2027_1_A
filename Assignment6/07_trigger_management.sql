set serveroutput on;

select
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
from user_triggers
order by table_name, trigger_name;

alter trigger trg_enrollments_audit disable;

update enrollments
set score = score
where enrollment_id = 1;

select count(*) as audit_rows_while_disabled
from enrollment_audit
where enrollment_id = 1;

rollback;

alter trigger trg_enrollments_audit enable;

select
    t.trigger_name,
    t.status as trigger_status,
    o.status as object_status
from user_triggers t
join user_objects o
  on o.object_name = t.trigger_name
 and o.object_type = 'TRIGGER'
order by t.trigger_name;

select
    object_name,
    object_type,
    status
from user_objects
where object_name in (
    'TRG_SUPPORT_PKG',
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
order by object_type, object_name;

select
    e.enrollment_id,
    s.first_name || ' ' || s.last_name as student_name,
    c.course_code,
    e.score,
    e.grade as stored_grade,
    case
        when e.score is null then null
        when round(e.score / 0.5) * 0.5 >= 90 then 'A'
        when round(e.score / 0.5) * 0.5 >= 80 then 'B'
        when round(e.score / 0.5) * 0.5 >= 70 then 'C'
        when round(e.score / 0.5) * 0.5 >= 60 then 'D'
        else 'F'
    end as expected_grade
from enrollments e
join students s on e.student_id = s.student_id
join courses c on e.course_id = c.course_id
where e.score is not null
  and nvl(e.grade, 'X') != nvl(
      case
          when round(e.score / 0.5) * 0.5 >= 90 then 'A'
          when round(e.score / 0.5) * 0.5 >= 80 then 'B'
          when round(e.score / 0.5) * 0.5 >= 70 then 'C'
          when round(e.score / 0.5) * 0.5 >= 60 then 'D'
          else 'F'
      end,
      'X'
  )
order by e.enrollment_id;

select
    c.course_id,
    c.course_code,
    c.max_students,
    count(e.enrollment_id) as active_enrollments
from courses c
join enrollments e on c.course_id = e.course_id
where e.status = 'Active'
group by c.course_id, c.course_code, c.max_students
having count(e.enrollment_id) > c.max_students
order by c.course_id;

select
    student_id,
    first_name,
    last_name,
    email,
    status
from students
where email != lower(email)
   or first_name != initcap(first_name)
   or last_name != initcap(last_name)
order by student_id;