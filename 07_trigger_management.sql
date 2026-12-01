-- ===========================================
-- PHASE 5.2: Trigger management (script for the database administrator)
-- Author : AHISHAKIYE Levis | ID: 27972
-- Run as : lecturer @ XEPDB1 (after the Go-Live test). Not part of the Go-Live script:
-- ALTER TRIGGER is DDL and commits (see README question 2).
-- ===========================================
set serveroutput on size unlimited
set linesize 200
set pagesize 100

-- 1. All my triggers: table, type, event and status
column trigger_name     format a32
column table_name       format a14
column trigger_type     format a20
column triggering_event format a36
select trigger_name, table_name, trigger_type, triggering_event, status
from   user_triggers
order by table_name, trigger_name;

-- 2. Disable the audit trigger and show that a change is not recorded
alter trigger trg_enrollments_audit disable;

select (select count(*) from enrollment_audit where enrollment_id = 1) as audit_rows_before
from   dual;

update enrollments set score = score where enrollment_id = 1;

select (select count(*) from enrollment_audit where enrollment_id = 1) as audit_rows_after
from   dual;

rollback;

alter trigger trg_enrollments_audit enable;

-- 3. Every trigger and package must be VALID and ENABLED
select object_name, object_type, status
from   user_objects
where  object_type = 'TRIGGER'
order by object_name;

select object_name, object_type, status
from   user_objects
where  object_type in ('PACKAGE', 'PACKAGE BODY')
and    object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG',
                       'REPORT_PKG', 'TRG_SUPPORT_PKG')
order by object_name, object_type;

select trigger_name, status
from   user_triggers
where  status <> 'ENABLED';

-- 4. The three Phase 0 baseline queries again
column student_name  format a22
column course_code   format a10
column stored_grade  format a12
column correct_grade format a13
select enrollment_id, student_name, course_code, score, stored_grade, correct_grade
from  (select e.enrollment_id,
              s.first_name || ' ' || s.last_name as student_name,
              c.course_code,
              e.score,
              e.grade as stored_grade,
              case when e.score >= 90 then 'A'
                   when e.score >= 80 then 'B'
                   when e.score >= 70 then 'C'
                   when e.score >= 60 then 'D'
                   else 'F'
              end as correct_grade
       from   enrollments e
       join   students s on s.student_id = e.student_id
       join   courses  c on c.course_id  = e.course_id
       where  e.score is not null)
where  nvl(stored_grade, '~') <> correct_grade
order by enrollment_id;

select c.course_code, c.max_students, count(*) as active_enrollments
from   courses c
join   enrollments e on e.course_id = c.course_id
where  e.status = 'Active'
group by c.course_id, c.course_code, c.max_students
having count(*) > c.max_students
order by c.course_code;

column first_name format a14
column last_name  format a14
column email      format a30
select student_id, first_name, last_name, email
from   students
where  email      <> lower(email)
   or  first_name <> initcap(first_name)
   or  last_name  <> initcap(last_name)
order by student_id;
