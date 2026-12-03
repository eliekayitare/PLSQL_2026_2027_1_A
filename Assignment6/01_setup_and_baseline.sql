-- ============================================================
-- Assignment 6 | Phase 0: Audit table + SQL baseline
-- Author: Rugema Bill Gates | ID: 28293
-- Run as LECTURER on XEPDB1 AFTER the Assignment 5 schema and packages exist.
-- ============================================================
set serveroutput on;

-- 0.1 Audit table (R7) ------------------------------------------
-- created only if it doesn't already exist so the script is rerunnable
declare
  v_count number;
begin
  select count(*) into v_count
  from   user_tables
  where  table_name = 'ENROLLMENT_AUDIT';

  if v_count = 0 then
    execute immediate q'[
      create table enrollment_audit (
        audit_id      number primary key,
        enrollment_id number,
        student_id    number,
        course_id     number,
        action        char(1) check (action in ('I','U','D')),
        old_status    varchar2(20),
        new_status    varchar2(20),
        old_score     number(5,2),
        new_score     number(5,2),
        old_grade     varchar2(2),
        new_grade     varchar2(2),
        changed_by    varchar2(30) default user,
        changed_at    timestamp    default systimestamp
      )]';
    dbms_output.put_line('ENROLLMENT_AUDIT created');
  else
    dbms_output.put_line('ENROLLMENT_AUDIT already exists, kept');
  end if;

  select count(*) into v_count
  from   user_sequences
  where  sequence_name = 'ENROLLMENT_AUDIT_SEQ';

  if v_count = 0 then
    execute immediate 'create sequence enrollment_audit_seq start with 1 increment by 1 nocache';
    dbms_output.put_line('ENROLLMENT_AUDIT_SEQ created');
  else
    dbms_output.put_line('ENROLLMENT_AUDIT_SEQ already exists, kept');
  end if;
end;
/

-- 0.2 Baseline query 1: grade mismatches -------------------------
-- Clean data → 0 rows. Record the count for the README.
select e.enrollment_id,
       s.first_name || ' ' || s.last_name as student_name,
       c.course_code,
       e.score,
       e.grade as stored_grade,
       reg_util_pkg.letter_grade(e.score) as correct_grade
from   enrollments e
join   students s on s.student_id = e.student_id
join   courses  c on c.course_id  = e.course_id
where  e.score is not null
and    e.grade <> reg_util_pkg.letter_grade(e.score);

-- 0.2 Baseline query 2: capacity check ---------------------------
select c.course_id, c.course_code, c.max_students,
       count(*) as active_enrollments
from   courses c
join   enrollments e on e.course_id = c.course_id
where  e.status = 'Active'
group  by c.course_id, c.course_code, c.max_students
having count(*) > c.max_students;

-- 0.2 Baseline query 3: formatting check -------------------------
select student_id, first_name, last_name, email
from   students
where  email      <> lower(email)
or     first_name <> initcap(first_name)
or     last_name  <> initcap(last_name);