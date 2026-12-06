-- ===========================================
-- SCRIPT  : 07_trigger_management.sql
-- Phase   : 5.2 - trigger management (for the database administrator)
-- Purpose : list the triggers, prove the audit trigger can be disabled and
--           re-enabled, check every object is VALID/ENABLED and re-run the
--           Phase 0 baseline
-- Note    : ALTER TRIGGER is DDL and commits any pending work, so run this
--           script only AFTER the Go-Live test has been rolled back.
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
SET SERVEROUTPUT ON
SET LINESIZE 200
column trigger_name format a30
column table_name format a15
column trigger_type format a20
column triggering_event format a40
column object_name format a30

-- 1. All triggers with table, type, event and status
select trigger_name, table_name, trigger_type, triggering_event, status
from user_triggers
order by trigger_name;

-- 2. Disable the audit trigger: an update must leave no audit row
select count(*) as audit_before from enrollment_audit;

alter trigger trg_enrollments_audit disable;

update enrollments set score = score where enrollment_id = 1;

select count(*) as audit_after from enrollment_audit;   -- same number as audit_before

rollback;

alter trigger trg_enrollments_audit enable;

-- 3. Every trigger and package must be VALID and ENABLED
select o.object_name, o.object_type, o.status, t.status as trigger_status
from user_objects o
left join user_triggers t on t.trigger_name = o.object_name
where o.object_type = 'TRIGGER'
or o.object_name in ('TRG_SUPPORT_PKG', 'REPORT_PKG')
order by o.object_name, o.object_type;

-- 4. Phase 0 baseline queries again (all three should now return no rows)

-- Baseline 1: grade mismatches
select e.enrollment_id,
       s.first_name || ' ' || s.last_name as student_name,
       c.course_code,
       e.score,
       e.grade as stored_grade,
       case when e.score >= 90 then 'A'
            when e.score >= 80 then 'B'
            when e.score >= 70 then 'C'
            when e.score >= 60 then 'D'
            else 'F' end as correct_grade
from enrollments e
join students s on s.student_id = e.student_id
join courses  c on c.course_id  = e.course_id
where e.score is not null
and nvl(e.grade, '?') <> case when e.score >= 90 then 'A'
                              when e.score >= 80 then 'B'
                              when e.score >= 70 then 'C'
                              when e.score >= 60 then 'D'
                              else 'F' end;

-- Baseline 2: capacity check
select c.course_id, c.course_code, c.max_students,
       count(e.enrollment_id) as active_count
from courses c
left join enrollments e on e.course_id = c.course_id and e.status = 'Active'
group by c.course_id, c.course_code, c.max_students
having count(e.enrollment_id) > c.max_students;

-- Baseline 3: formatting check
select student_id, first_name, last_name, email
from students
where email      <> lower(trim(email))
or    first_name <> initcap(trim(first_name))
or    last_name  <> initcap(trim(last_name));
