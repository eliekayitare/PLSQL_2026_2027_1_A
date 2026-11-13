-- phase 2: helper functions

-- ===========================================
-- function: fn_letter_grade
-- purpose : converts a numeric score to a letter grade.
-- params  : p_score in number
-- returns :i return the letter grade (A, B, C, D, or F) based on the student's score.
-- rules   : r6
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace function fn_letter_grade (
    p_score in number
) return varchar2
is
begin
    if p_score is null then return null;
    elsif p_score >= 90 then return 'a';
    elsif p_score >= 80 then return 'b';
    elsif p_score >= 70 then return 'c';
    elsif p_score >= 60 then return 'd';
    else return 'f';
    end if;
end fn_letter_grade;
/

-- ===========================================
-- function: fn_student_name
-- purpose : returns a student's first and last name.
-- params  : p_student_id in students.student_id%type
-- returns : i return the full name of a student.
-- rules   : supports r1/r8 messages; no data changes.
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace function fn_student_name (
    p_student_id in students.student_id%type
) return varchar2
is
    v_name varchar2(101);
begin
    select first_name || ' ' || last_name
      into v_name
      from students
     where student_id = p_student_id;
    return v_name;
exception
    when no_data_found then return 'unknown student';
end fn_student_name;
/

-- ===========================================
-- function: fn_seats_left
-- purpose : returns course capacity minus active enrollments.
-- params  : p_course_id in courses.course_id%type
-- returns : i return the number of available seats in a course.
--           i return null if the course does not exist.
-- rules   : r3
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace function fn_seats_left (
    p_course_id in courses.course_id%type
) return number
is
    v_max_students courses.max_students%type;
    v_active_count number;
begin
    select max_students
      into v_max_students
      from courses
     where course_id = p_course_id;

    select count(*)
      into v_active_count
      from enrollments
     where course_id = p_course_id
       and status = 'Active';

    return v_max_students - v_active_count;
exception
    when no_data_found then return null;
end fn_seats_left;
/

-- ===========================================
-- function: fn_student_average
-- purpose : averages a student's non-null graded scores.
-- params  : p_student_id in students.student_id%type
-- returns : i return the average score of a student's graded courses.
-- rules   : r7
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace function fn_student_average (
    p_student_id in students.student_id%type
) return number
is
    v_average number;
begin
    select round(avg(score), 2)
      into v_average
      from enrollments
     where student_id = p_student_id
       and score is not null;
    return v_average;
end fn_student_average;
/

-- ===========================================
-- function: fn_can_enroll
-- purpose : returns the first enrollment rule failure, or ok.
-- params  : p_student_id in students.student_id%type,
--           p_course_id in courses.course_id%type
-- returns : i return a validation message indicating whether
--           a student can enroll in a particular course.
-- rules   : r1, r2, r3, r4 (in required checking order).
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace function fn_can_enroll (
    p_student_id in students.student_id%type,
    p_course_id  in courses.course_id%type
) return varchar2
is
    v_status students.status%type;
    v_gpa students.gpa%type;
    v_course_code courses.course_code%type;
    v_count number;
begin
    begin
        select status, gpa
          into v_status, v_gpa
          from students
         where student_id = p_student_id;
    exception
        when no_data_found then return 'student not found';
    end;

    if nvl(v_status, 'unknown') <> 'Active' then
        return 'student not active';
    end if;

    begin
        select course_code
          into v_course_code
          from courses
         where course_id = p_course_id;
    exception
        when no_data_found then return 'course not found';
    end;

    select count(*)
      into v_count
      from enrollments
     where student_id = p_student_id
       and course_id = p_course_id;

    if v_count > 0 then return 'already enrolled'; end if;

    if nvl(fn_seats_left(p_course_id), 0) <= 0 then
        return 'course full';
    end if;

   if substr(v_course_code, 3, 1) = '5'and nvl(v_gpa, 0) < 3.0 then
    return 'gpa too low';
end if;

    return 'ok';
end fn_can_enroll;
/


select course_code, fn_letter_grade(87.3) as letter_grade,
       fn_seats_left(course_id) as seats_left
from courses
where rownum <= 5;

select student_id, fn_student_name(student_id) as student_name,
       fn_student_average(student_id) as average_score
from students
where rownum <= 5;

select fn_can_enroll(1010, 103) as enrollment_check from dual;
