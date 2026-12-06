-- ===========================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- Phase   : 0 - audit table, sequence and SQL baseline
-- Purpose : create ENROLLMENT_AUDIT and its sequence, then measure how
--           clean the data is BEFORE any trigger exists
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
SET SERVEROUTPUT ON

-- 0.1 The audit table and its sequence (safe to re-run).
-- The table is first created empty from ENROLLMENTS so the old/new columns
-- get exactly the same data types, then the extra columns are added.
declare
  n number;
begin
  select count(*) into n from user_tables where table_name = 'ENROLLMENT_AUDIT';
  if n = 0 then
    execute immediate q'[create table enrollment_audit as
      select enrollment_id, student_id, course_id,
             case when 1=1 then status end old_status,
             case when 1=1 then status end new_status,
             case when 1=1 then score  end old_score,
             case when 1=1 then score  end new_score,
             case when 1=1 then grade  end old_grade,
             case when 1=1 then grade  end new_grade
      from enrollments where 1=0]';
    execute immediate q'[alter table enrollment_audit add (
      audit_id   number primary key,
      action     char(1) not null check (action in ('I','U','D')),
      changed_by varchar2(30) default user,
      changed_at timestamp default systimestamp)]';
    dbms_output.put_line('ENROLLMENT_AUDIT created');
  else
    dbms_output.put_line('ENROLLMENT_AUDIT already exists, kept as is');
  end if;

  select count(*) into n from user_sequences where sequence_name = 'ENROLLMENT_AUDIT_SEQ';
  if n = 0 then
    execute immediate 'create sequence enrollment_audit_seq';
    dbms_output.put_line('ENROLLMENT_AUDIT_SEQ created');
  else
    dbms_output.put_line('ENROLLMENT_AUDIT_SEQ already exists, kept as is');
  end if;
end;
/

-- 0.2 SQL baseline - keep the output; the same three queries run again in script 07.

-- Baseline 1: grade mismatches (correct grade calculated with CASE, rule R5)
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

-- Baseline 2: capacity check (an empty result is a valid answer)
select c.course_id, c.course_code, c.max_students,
       count(e.enrollment_id) as active_count
from courses c
left join enrollments e on e.course_id = c.course_id and e.status = 'Active'
group by c.course_id, c.course_code, c.max_students
having count(e.enrollment_id) > c.max_students;

-- Baseline 3: formatting check (e-mail not lower case, names not proper case)
select student_id, first_name, last_name, email
from students
where email      <> lower(trim(email))
or    first_name <> initcap(trim(first_name))
or    last_name  <> initcap(trim(last_name));
