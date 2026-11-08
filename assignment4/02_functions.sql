set serveroutput on size unlimited

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
create or replace function fn_letter_grade (
  p_score in number
) return varchar2 is
begin
  return case
           when p_score is null then null
           when p_score >= 90   then 'A'
           when p_score >= 80   then 'B'
           when p_score >= 70   then 'C'
           when p_score >= 60   then 'D'
           else 'F'
         end;
end fn_letter_grade;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns first and last name of a student
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 full name, or 'Unknown student' if the ID does not exist
-- Rules : none
-- Author : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
create or replace function fn_student_name (
  p_student_id in students.student_id%type
) return varchar2 is
  v_name varchar2(101);
begin
  select first_name || ' ' || last_name
    into v_name
    from students
   where student_id = p_student_id;
  return v_name;
exception
  when no_data_found then
    return 'Unknown student';
end fn_student_name;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : seats still free in a course
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students - Active enrollments), NULL if course does not exist
-- Rules : R3
-- Author : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
create or replace function fn_seats_left (
  p_course_id in courses.course_id%type
) return number is
  v_max    courses.max_students%type;
  v_active number;
begin
  select max_students
    into v_max
    from courses
   where course_id = p_course_id;

  select count(*)
    into v_active
    from enrollments
   where course_id = p_course_id
     and status = 'Active';

  return v_max - v_active;
exception
  when no_data_found then
    return null;
end fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals, NULL if nothing is graded
-- Rules : R7 (average part)
-- Author : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
create or replace function fn_student_average (
  p_student_id in students.student_id%type
) return number is
  v_avg number;
begin
  select round(avg(score), 2)
    into v_avg
    from enrollments
   where student_id = p_student_id
     and score is not null;
  return v_avg;
end fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks if a student may enroll in a course
-- Params : p_student_id IN students.student_id%TYPE,
--          p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK' or the first failing rule
--           (STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
--            ALREADY ENROLLED, COURSE FULL, GPA TOO LOW)
-- Rules : R1, R2, R3, R4
-- Author : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
create or replace function fn_can_enroll (
  p_student_id in students.student_id%type,
  p_course_id  in courses.course_id%type
) return varchar2 is
  c_min_gpa_500    constant number := 3.0;
  c_advanced_level constant number := 5;
  v_status  students.status%type;
  v_gpa     students.gpa%type;
  v_code    courses.course_code%type;
  v_already number;
begin
  begin
    select status, gpa
      into v_status, v_gpa
      from students
     where student_id = p_student_id;
  exception
    when no_data_found then
      return 'STUDENT NOT FOUND';
  end;

  if nvl(v_status, 'x') <> 'Active' then
    return 'STUDENT NOT ACTIVE';
  end if;

  begin
    select course_code
      into v_code
      from courses
     where course_id = p_course_id;
  exception
    when no_data_found then
      return 'COURSE NOT FOUND';
  end;

  select count(*)
    into v_already
    from enrollments
   where student_id = p_student_id
     and course_id  = p_course_id;
  if v_already > 0 then
    return 'ALREADY ENROLLED';
  end if;

  if fn_seats_left(p_course_id) <= 0 then
    return 'COURSE FULL';
  end if;

  if to_number(substr(regexp_substr(v_code, '[0-9]+'), 1, 1)) = c_advanced_level
     and nvl(v_gpa, 0) < c_min_gpa_500 then
    return 'GPA TOO LOW';
  end if;

  return 'OK';
end fn_can_enroll;
/

-- calls that prove all five functions work inside select statements
select course_code, course_name, fn_seats_left(course_id) as seats_left
from courses
order by course_code;

select student_id,
       fn_student_name(student_id)    as student_name,
       fn_student_average(student_id) as avg_score
from students
order by student_id
fetch first 10 rows only;

select enrollment_id, score, fn_letter_grade(score) as letter_grade
from enrollments
order by enrollment_id
fetch first 10 rows only;

select s.student_id,
       c.course_code,
       fn_can_enroll(s.student_id, c.course_id) as can_enroll
from students s
cross join courses c
where s.student_id in (1001, 1016, 1049)
  and c.course_code in ('CS101', 'CS501', 'CS301')
order by s.student_id, c.course_code;