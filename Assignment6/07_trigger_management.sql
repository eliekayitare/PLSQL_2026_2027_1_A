-- ===========================================
-- script  : trigger_management
-- purpose : inspect, disable, re-enable and verify triggers
-- rules   : trigger operation checks
-- public  : trigger status queries and validation checks
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

select trigger_name,table_name,trigger_type,triggering_event,status
from user_triggers
where trigger_name like 'TRG_%'
order by table_name,trigger_name;
alter trigger trg_enrollments_audit disable;
update enrollments
set score=score
where enrollment_id=1;
select count(*) audit_rows
from enrollment_audit
where enrollment_id=1;
rollback;
alter trigger trg_enrollments_audit enable;
select trigger_name,status
from user_triggers
where trigger_name like 'TRG_%'
order by trigger_name;
select object_name,object_type,status
from user_objects
where object_name in ('TRG_SUPPORT_PKG','REPORT_PKG');

-- rerun all three baseline queries from script 01 after go-live.

-- Phase 0 baseline queries after go-live (capture outputs for the report).
select e.enrollment_id, s.first_name || ' ' || s.last_name student_name,
       c.course_code, e.score, e.grade stored_grade,
       case when e.score >= 90 then 'A'
            when e.score >= 80 then 'B'
            when e.score >= 70 then 'C'
            when e.score >= 60 then 'D'
            else 'F' end correct_grade
from enrollments e
join students s on s.student_id = e.student_id
join courses c on c.course_id = e.course_id
where e.score is not null
  and nvl(e.grade, '#') <> case when e.score >= 90 then 'A'
                                when e.score >= 80 then 'B'
                                when e.score >= 70 then 'C'
                                when e.score >= 60 then 'D'
                                else 'F' end;

select c.course_id, c.course_code, c.max_students,
       count(case when e.status = 'Active' then 1 end) active_count
from courses c
left join enrollments e on e.course_id = c.course_id
group by c.course_id, c.course_code, c.max_students
having count(case when e.status = 'Active' then 1 end) > c.max_students;

select student_id, first_name, last_name, email
from students
where email <> lower(email)
   or first_name <> initcap(first_name)
   or last_name <> initcap(last_name);
