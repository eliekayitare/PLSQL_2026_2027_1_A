-- ===========================================
-- PHASE 0: Setup and SQL baseline
-- Course : INSY 8311 - Database Development with PL/SQL
-- Project: Guarding the Registrar Data - Triggers (Assignment 6)
-- Author : AHISHAKIYE Levis | ID: 27972
-- Run as : lecturer @ XEPDB1
-- ===========================================
set serveroutput on size unlimited
set linesize 200
set pagesize 100

-- 0.1 The audit table and its sequence.
-- They are created only when they are missing, so the script can be run twice.
-- The columns copy the data types of ENROLLMENTS (status VARCHAR2(20),
-- score NUMBER(5,2), grade VARCHAR2(2)).
declare
  v_count number;
begin
  select count(*) into v_count from user_tables where table_name = 'ENROLLMENT_AUDIT';
  if v_count = 0 then
    execute immediate '
      CREATE TABLE enrollment_audit (
        audit_id      NUMBER PRIMARY KEY,
        enrollment_id NUMBER,
        student_id    NUMBER,
        course_id     NUMBER,
        action        CHAR(1) NOT NULL
                      CONSTRAINT chk_enrollment_audit_action CHECK (action IN (''I'',''U'',''D'')),
        old_status    VARCHAR2(20),
        new_status    VARCHAR2(20),
        old_score     NUMBER(5,2),
        new_score     NUMBER(5,2),
        old_grade     VARCHAR2(2),
        new_grade     VARCHAR2(2),
        changed_by    VARCHAR2(30) DEFAULT USER,
        changed_at    TIMESTAMP    DEFAULT SYSTIMESTAMP
      )';
    dbms_output.put_line('Table ENROLLMENT_AUDIT created');
  else
    dbms_output.put_line('Table ENROLLMENT_AUDIT already exists - kept');
  end if;

  select count(*) into v_count from user_sequences where sequence_name = 'ENROLLMENT_AUDIT_SEQ';
  if v_count = 0 then
    execute immediate 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1';
    dbms_output.put_line('Sequence ENROLLMENT_AUDIT_SEQ created');
  else
    dbms_output.put_line('Sequence ENROLLMENT_AUDIT_SEQ already exists - kept');
  end if;
end;
/

-- Structure of the new table
desc enrollment_audit

-- 0.2 SQL baseline: how clean is the data BEFORE any trigger exists?
-- Run these three queries again at the end (script 07).

-- Query 1: graded enrollments whose stored grade is not the grade R5 gives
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

-- Query 2: courses with more Active enrollments than max_students (empty = valid answer)
select c.course_code, c.max_students, count(*) as active_enrollments
from   courses c
join   enrollments e on e.course_id = c.course_id
where  e.status = 'Active'
group by c.course_id, c.course_code, c.max_students
having count(*) > c.max_students
order by c.course_code;

-- Query 3: students whose e-mail is not lower case or whose names are not in proper case
column first_name format a14
column last_name  format a14
column email      format a30
select student_id, first_name, last_name, email
from   students
where  email      <> lower(email)
   or  first_name <> initcap(first_name)
   or  last_name  <> initcap(last_name)
order by student_id;

-- Current state of the tables (used again in test G18)
select (select count(*) from enrollments)       as enrollments,
       (select count(*) from students)          as students,
       (select count(*) from courses)           as courses,
       (select count(*) from enrollment_audit)  as audit_rows
from   dual;
