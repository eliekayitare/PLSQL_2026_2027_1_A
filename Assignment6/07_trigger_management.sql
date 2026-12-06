set serveroutput on size unlimited

-- DBA script, run after 06_go_live_test.sql.
-- ALTER TRIGGER is DDL: it commits whatever is pending first, so it is
-- kept out of the Go-Live test, which must end with a ROLLBACK.

-- 1. all my triggers
select trigger_name, table_name, trigger_type, triggering_event, status
  from user_triggers
 where trigger_name like 'TRG\_%' escape '\'
 order by table_name, trigger_name;

-- 2. switch the audit trigger off, change a row, check no audit row was written
alter trigger trg_enrollments_audit disable;

select trigger_name, status
  from user_triggers
 where trigger_name = 'TRG_ENROLLMENTS_AUDIT';

variable b_audit_before number

begin
  select count(*) into :b_audit_before from enrollment_audit;
end;
/

update enrollments
   set score = score
 where enrollment_id = 1;

select (select count(*) from enrollment_audit) as audit_rows_now,
       :b_audit_before                         as audit_rows_before,
       case
         when (select count(*) from enrollment_audit) = :b_audit_before
         then 'no audit row written'
         else 'an audit row was written'
       end                                     as result
  from dual;

rollback;

alter trigger trg_enrollments_audit enable;

-- 3. every trigger and the packages they use are VALID and ENABLED
select o.object_name,
       o.object_type,
       o.status        as valid_status,
       t.status        as enabled_status
  from user_objects  o
  left join user_triggers t on t.trigger_name = o.object_name
 where (o.object_type = 'TRIGGER' and o.object_name like 'TRG\_%' escape '\')
    or o.object_name in ('TRG_SUPPORT_PKG', 'REPORT_PKG')
 order by o.object_type, o.object_name;

-- 4. the three Phase 0 baseline queries again

-- grade mismatches
select *
  from (select e.enrollment_id,
               s.first_name || ' ' || s.last_name as student_name,
               c.course_code,
               e.score,
               e.grade                            as stored_grade,
               case
                 when e.score >= 90 then 'A'
                 when e.score >= 80 then 'B'
                 when e.score >= 70 then 'C'
                 when e.score >= 60 then 'D'
                 else 'F'
               end                                as correct_grade
          from enrollments e
          join students    s on s.student_id = e.student_id
          join courses     c on c.course_id  = e.course_id
         where e.score is not null)
 where stored_grade is null
    or stored_grade <> correct_grade
 order by enrollment_id;

-- capacity check
select c.course_id,
       c.course_code,
       c.max_students,
       count(e.enrollment_id) as active_enrollments
  from courses     c
  join enrollments e
    on e.course_id = c.course_id
   and e.status    = 'Active'
 group by c.course_id, c.course_code, c.max_students
having count(e.enrollment_id) > c.max_students
 order by c.course_code;

-- formatting check
select student_id,
       first_name,
       last_name,
       email,
       case when email      <> lower(email)        then 'email '      end
       || case when first_name <> initcap(first_name) then 'first_name ' end
       || case when last_name  <> initcap(last_name)  then 'last_name'   end as problem
  from students
 where email      <> lower(email)
    or first_name <> initcap(first_name)
    or last_name  <> initcap(last_name)
 order by student_id;
