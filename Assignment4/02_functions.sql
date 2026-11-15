-- INSY 8311 - Assignment 4: Registrar Module
-- Phase 1: Helper functions
-- Author: Rugema Bill Gates | ID: 28293

set serveroutput on;

-- =============================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6, R9
-- Author  : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace function fn_letter_grade(
  p_score in enrollments.score%type
) return varchar2 is
begin
  return case
    when p_score is null then null
    when p_score >= 90 then 'A'
    when p_score >= 80 then 'B'
    when p_score >= 70 then 'C'
    when p_score >= 60 then 'D'
    else 'F'
  end;
end;
/


-- =============================================
-- FUNCTION: fn_student_name
-- Purpose : returns first and last name of a student
-- Params  : p_student_id IN NUMBER
-- Returns : VARCHAR2, or 'Unknown student' if the id does not exist
-- Rules   : R9
-- Author  : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace function fn_student_name(
  p_student_id in students.student_id%type
) return varchar2 is
  v_name varchar2(101);
begin
  select first_name || ' ' || last_name into v_name
  from students
  where student_id = p_student_id;

  return v_name;
exception
  when no_data_found then
    return 'Unknown student';
end;
/


-- =============================================
-- FUNCTION: fn_seats_left
-- Purpose : seats still free in a course
-- Params  : p_course_id IN NUMBER
-- Returns : NUMBER (max_students - Active enrollments), NULL if no such course
-- Rules   : R3, R9
-- Author  : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace function fn_seats_left(
  p_course_id in courses.course_id%type
) return number is
  v_max courses.max_students%type;
  v_taken number;
begin
  select max_students into v_max
  from courses
  where course_id = p_course_id;

  select count(*) into v_taken
  from enrollments
  where course_id = p_course_id and status = 'Active';

  return v_max - v_taken;
exception
  when no_data_found then
    return null;
end;
/


-- =============================================
-- FUNCTION: fn_student_average
-- Purpose : average of the graded scores of a student
-- Params  : p_student_id IN NUMBER
-- Returns : NUMBER (2 decimals), NULL if nothing is graded
-- Rules   : R9
-- Author  : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace function fn_student_average(
  p_student_id in students.student_id%type
) return number is
  v_avg number;
begin
  -- avg of no rows is just null so no exception needed
  select round(avg(score), 2) into v_avg
  from enrollments
  where student_id = p_student_id and score is not null;

  return v_avg;
end;
/


-- =============================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks if a student can enroll in a course
-- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
-- Returns : VARCHAR2, 'OK' or the first rule that fails:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3, R4, R9
-- Author  : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace function fn_can_enroll(
  p_student_id in students.student_id%type,
  p_course_id in courses.course_id%type
) return varchar2 is
  v_status students.status%type;
  v_gpa students.gpa%type;
  v_code courses.course_code%type;
  v_count number;
begin
  begin
    select status, gpa into v_status, v_gpa
    from students
    where student_id = p_student_id;
  exception
    when no_data_found then
      return 'STUDENT NOT FOUND';
  end;

  -- R1
  if nvl(v_status, 'x') <> 'Active' then
    return 'STUDENT NOT ACTIVE';
  end if;

  begin
    select course_code into v_code
    from courses
    where course_id = p_course_id;
  exception
    when no_data_found then
      return 'COURSE NOT FOUND';
  end;

  -- R2
  select count(*) into v_count
  from enrollments
  where student_id = p_student_id and course_id = p_course_id;

  if v_count > 0 then
    return 'ALREADY ENROLLED';
  end if;

  -- R3, using fn_seats_left
  if fn_seats_left(p_course_id) <= 0 then
    return 'COURSE FULL';
  end if;

  -- R4, 500 level = first digit in the course code is 5
  if regexp_substr(v_code, '[0-9]') = '5' and v_gpa < 3.0 then
    return 'GPA TOO LOW';
  end if;

  return 'OK';
end;
/


-- one select calling all 5 functions on real rows
select s.student_id,
       fn_student_name(s.student_id) as student_name,
       fn_student_average(s.student_id) as average_score,
       fn_letter_grade(fn_student_average(s.student_id)) as average_grade,
       c.course_code,
       fn_seats_left(c.course_id) as seats_left,
       fn_can_enroll(s.student_id, c.course_id) as can_enroll
from students s
cross join courses c
where s.student_id between 1001 and 1005
and c.course_id between 101 and 103
order by s.student_id, c.course_id;


-- edge cases (id that does not exist, null score)
select fn_student_name(9999) as unknown_student,
       fn_seats_left(999) as unknown_course_seats,
       fn_letter_grade(null) as null_grade,
       fn_can_enroll(9999, 101) as no_student,
       fn_can_enroll(1030, 999) as no_course
from dual;
