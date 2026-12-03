-- ============================================================
-- Assignment 6 | Phase 5 (part 2): Trigger management for the DBA
-- Author: Rugema Bill Gates | ID: 28293
-- ============================================================
SET SERVEROUTPUT ON;

prompt ========== 1. List every trigger this project created ==========
select trigger_name, table_name, trigger_type, triggering_event, status
from   user_triggers
where  trigger_name in (
  'TRG_STUDENTS_VALIDATE',
  'TRG_ENROLLMENTS_BEFORE_INSERT',
  'TRG_ENROLLMENTS_SCORE',
  'TRG_COURSES_PROTECT',
  'TRG_ENROLLMENTS_AUDIT',
  'TRG_STUDENTS_STATUS_CASCADE',
  'TRG_ENROLLMENTS_CAPACITY',
  'TRG_ENROLLMENTS_MAINTENANCE')
order  by trigger_name;

prompt ========== 2. Disable audit, prove no audit row, rollback, re-enable ==========
alter trigger trg_enrollments_audit disable;
select trigger_name, status from user_triggers where trigger_name = 'TRG_ENROLLMENTS_AUDIT';

update enrollments set score = score where enrollment_id = 1;

select count(*) as audit_rows_for_e1
from   enrollment_audit
where  enrollment_id = 1;

rollback;

alter trigger trg_enrollments_audit enable;
select trigger_name, status from user_triggers where trigger_name = 'TRG_ENROLLMENTS_AUDIT';

prompt ========== 3. Every trigger and package is VALID / ENABLED ==========
select trigger_name, status
from   user_triggers
where  trigger_name in (
  'TRG_STUDENTS_VALIDATE','TRG_ENROLLMENTS_BEFORE_INSERT',
  'TRG_ENROLLMENTS_SCORE','TRG_COURSES_PROTECT',
  'TRG_ENROLLMENTS_AUDIT','TRG_STUDENTS_STATUS_CASCADE',
  'TRG_ENROLLMENTS_CAPACITY','TRG_ENROLLMENTS_MAINTENANCE');

select object_name, object_type, status
from   user_objects
where  object_name in ('TRG_SUPPORT_PKG','REPORT_PKG','REG_UTIL_PKG',
                       'REG_CONSTANTS_PKG','REGISTRAR_PKG');

prompt ========== 4. Phase 0 baseline queries again ==========
select e.enrollment_id,
       s.first_name || ' ' || s.last_name as student_name,
       c.course_code, e.score, e.grade as stored_grade,
       reg_util_pkg.letter_grade(e.score) as correct_grade
from   enrollments e
join   students s on s.student_id = e.student_id
join   courses  c on c.course_id  = e.course_id
where  e.score is not null
and    (e.grade is null or e.grade <> reg_util_pkg.letter_grade(e.score));

select c.course_id, c.course_code, c.max_students, count(*) as active_enrollments
from   courses c
join   enrollments e on e.course_id = c.course_id
where  e.status = 'Active'
group  by c.course_id, c.course_code, c.max_students
having count(*) > c.max_students;

select student_id, first_name, last_name, email
from   students
where  email      <> lower(email)
or     first_name <> initcap(first_name)
or     last_name  <> initcap(last_name);

prompt ===== Trigger compilation and enabled status =====
select o.object_name, o.status as compilation_status, t.status as trigger_status
from user_objects o join user_triggers t on o.object_name = t.trigger_name
where o.object_type = 'TRIGGER' order by o.object_name;
show errors trigger trg_enrollments_capacity
begin
  trg_support_pkg.set_maintenance_mode(false);
end;
/
