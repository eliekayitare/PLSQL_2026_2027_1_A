-- ===========================================
-- script  : 07_trigger_management.sql
-- phase   : 5.2 - trigger management for the database administrator
-- author  : Alliance | id: 28756
-- ===========================================
-- run this script after the go-live test (script 06), not inside it:
-- alter trigger is a ddl statement and ends the current transaction.
set serveroutput on size unlimited
set linesize 200
set pagesize 100
column trigger_name     format a30
column table_name       format a14
column trigger_type     format a20
column triggering_event format a34
column object_name      format a30
column object_type      format a14

-- 1. all my triggers with table, type, triggering event and status
select trigger_name, table_name, trigger_type, triggering_event, status
  from user_triggers
 where trigger_name like 'TRG\_%' escape '\'
 order by table_name, trigger_name;

-- 2. disable the audit trigger, change a row, show that no audit row was written
alter trigger trg_enrollments_audit disable;

select trigger_name, status
  from user_triggers
 where trigger_name = 'TRG_ENROLLMENTS_AUDIT';

declare
  v_id     enrollments.enrollment_id%type;
  v_start  timestamp := systimestamp;
  v_rows   pls_integer;
  v_audit  pls_integer;
begin
  -- the first enrollment of the table (found with sql)
  select min(enrollment_id) into v_id from enrollments;

  update enrollments set score = score where enrollment_id = v_id;
  v_rows := sql%rowcount;

  select count(*)
    into v_audit
    from enrollment_audit
   where enrollment_id = v_id
     and changed_at   >= v_start;

  dbms_output.put_line('enrollment ' || v_id || ': ' || v_rows || ' row updated, '
                       || v_audit || ' audit rows written while the trigger is disabled');

  rollback;   -- undo the update before the next ddl statement commits anything
end;
/

-- the trigger is switched on again (this is also ddl)
alter trigger trg_enrollments_audit enable;

-- the same update with the trigger enabled writes an audit row (rolled back again)
declare
  v_id     enrollments.enrollment_id%type;
  v_start  timestamp := systimestamp;
  v_audit  pls_integer;
begin
  select min(enrollment_id) into v_id from enrollments;
  update enrollments set score = score where enrollment_id = v_id;

  select count(*)
    into v_audit
    from enrollment_audit
   where enrollment_id = v_id
     and changed_at   >= v_start;

  dbms_output.put_line('enrollment ' || v_id || ': ' || v_audit
                       || ' audit row(s) written while the trigger is enabled');
  rollback;
end;
/

-- 3. every trigger and the package are valid and enabled
select t.trigger_name,
       t.status           as trigger_status,
       o.status           as object_status
  from user_triggers t
  join user_objects  o
    on o.object_name = t.trigger_name
   and o.object_type = 'TRIGGER'
 where t.trigger_name like 'TRG\_%' escape '\'
 order by t.trigger_name;

select object_name, object_type, status
  from user_objects
 where object_name in ('TRG_SUPPORT_PKG', 'REPORT_PKG', 'REG_UTIL_PKG')
   and object_type in ('PACKAGE', 'PACKAGE BODY')
 order by object_name, object_type;

-- 4. the three phase 0 baseline queries again

-- query 1: grade mismatches
select e.enrollment_id,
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
  from enrollments e
  join students s on s.student_id = e.student_id
  join courses  c on c.course_id  = e.course_id
 where e.score is not null
   and nvl(e.grade, '#') <> case
                              when e.score >= 90 then 'A'
                              when e.score >= 80 then 'B'
                              when e.score >= 70 then 'C'
                              when e.score >= 60 then 'D'
                              else 'F'
                            end
 order by e.enrollment_id;

-- query 2: capacity check
select c.course_code,
       c.max_students,
       count(*) as active_enrollments
  from courses c
  join enrollments e on e.course_id = c.course_id
 where e.status = 'Active'
 group by c.course_code, c.max_students
having count(*) > c.max_students
 order by c.course_code;

-- query 3: formatting check
select student_id, first_name, last_name, email
  from students
 where email      <> lower(email)
    or first_name <> initcap(first_name)
    or last_name  <> initcap(last_name)
 order by student_id;