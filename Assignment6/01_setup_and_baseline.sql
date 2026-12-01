-- ============================================================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- Purpose : Phase 0 - Create ENROLLMENT_AUDIT table/sequence and run SQL
--           baseline queries before creating any triggers (Rules R1, R4, R5)
-- Author  : Kelly Tuyisenge | ID: 28417
-- ============================================================================
set serveroutput on size unlimited
set linesize 220

-- ----------------------------------------------------------------------------
-- 0.1 Create ENROLLMENT_AUDIT table and sequence
-- ----------------------------------------------------------------------------
create table enrollment_audit (
    audit_id       number primary key,
    enrollment_id  number,
    student_id     number,
    course_id      number,
    action         char(1) check (action in ('I', 'U', 'D')),
    old_status     varchar2(20),
    new_status     varchar2(20),
    old_score      number(5,2),
    new_score      number(5,2),
    old_grade      varchar2(2),
    new_grade      varchar2(2),
    changed_by     varchar2(30) default user,
    changed_at     timestamp    default systimestamp
);

create sequence enrollment_audit_seq
    start with 1
    increment by 1
    nocache;

-- Verify audit table and sequence exist
select table_name from user_tables where table_name = 'ENROLLMENT_AUDIT';
select sequence_name from user_sequences where sequence_name = 'ENROLLMENT_AUDIT_SEQ';

-- ----------------------------------------------------------------------------
-- 0.2 Baseline Query 1: Grade mismatches (Rule R5)
-- Graded enrollments whose stored grade does not match R5 score mapping
-- ----------------------------------------------------------------------------
prompt === BASELINE 1: GRADE MISMATCHES ===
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
  and (e.grade is null or e.grade <> case
                                          when e.score >= 90 then 'A'
                                          when e.score >= 80 then 'B'
                                          when e.score >= 70 then 'C'
                                          when e.score >= 60 then 'D'
                                          else 'F'
                                      end)
order by e.enrollment_id;

-- ----------------------------------------------------------------------------
-- 0.2 Baseline Query 2: Capacity check (Rule R4)
-- Courses whose Active enrollments exceed max_students
-- ----------------------------------------------------------------------------
prompt === BASELINE 2: CAPACITY CHECK ===
select c.course_id,
       c.course_code,
       c.course_name,
       c.max_students,
       count(e.enrollment_id) as active_enrollments
from courses c
join enrollments e on e.course_id = c.course_id
where e.status = 'Active'
group by c.course_id, c.course_code, c.course_name, c.max_students
having count(e.enrollment_id) > c.max_students
order by c.course_id;

-- ----------------------------------------------------------------------------
-- 0.2 Baseline Query 3: Formatting check (Rule R1)
-- Students whose email is not lowercase or first/last name is not INITCAP
-- ----------------------------------------------------------------------------
prompt === BASELINE 3: STUDENT FORMATTING CHECK ===
select student_id,
       first_name,
       last_name,
       email,
       status
from students
where email <> lower(email)
   or first_name <> initcap(trim(first_name))
   or last_name  <> initcap(trim(last_name))
order by student_id;
