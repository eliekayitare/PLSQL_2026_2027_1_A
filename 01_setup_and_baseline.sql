-- script: 02_functions.sql
-- purpose: system helper functions for calculations and validation checks
-- ====================================================================

-- 1.1 fn_letter_grade
create or replace function fn_letter_grade (
    p_score in number
) return varchar2 is
-- ====================================================================
-- function: fn_letter_grade
-- purpose : converts a numeric score to its matching letter grade
-- params  : p_score in number
-- returns : varchar2 (a-f), or null when p_score is null
-- rules   : r6
-- ====================================================================
begin
    if p_score is null then
        return null;
    elsif p_score >= 90 then return 'a';
    elsif p_score >= 80 then return 'b';
    elsif p_score >= 70 then return 'c';
    elsif p_score >= 60 then return 'd';
    else return 'f';
    end if;
end fn_letter_grade;
/

-- 1.2 fn_student_name
create or replace function fn_student_name (
    p_student_id in students.student_id%type
) return varchar2 is
-- ====================================================================
-- function: fn_student_name
-- purpose : returns combined first and last name
-- params  : p_student_id in number
-- returns : varchar2 full name or 'unknown student'
-- ====================================================================
    v_name varchar2(100);
begin
    select first_name || ' ' || last_name 
    into v_name 
    from students 
    where student_id = p_student_id;
    
    return v_name;
exception
    when no_data_found then
        return 'unknown student';
end fn_student_name;
/

-- 1.3 fn_seats_left
create or replace function fn_seats_left (
    p_course_id in courses.course_id%type
) return number is
-- ====================================================================
-- function: fn_seats_left
-- purpose : calculates available seats left in a given course
-- params  : p_course_id in number
-- returns : number (remaining seats) or null if course doesn't exist
-- rules   : r3
-- ====================================================================
    v_max_students       courses.max_students%type;
    v_active_enrollments number;
begin
    select max_students
    into v_max_students
    from courses
    where course_id = p_course_id;
    
    select count(*) 
    into v_active_enrollments 
    from enrollments 
    where course_id = p_course_id
      and status = 'active';
    
    return (v_max_students - v_active_enrollments);
exception
    when no_data_found then
        return null;
end fn_seats_left;
/

-- 1.4 fn_student_average
create or replace function fn_student_average (
    p_student_id in students.student_id%type
) return number is
-- ====================================================================
-- function: fn_student_average
-- purpose : computes average of a student's graded course scores
-- params  : p_student_id in number
-- returns : number rounded to 2 decimal places, or null
-- rules   : r7
-- ====================================================================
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

-- 1.5 fn_can_enroll
create or replace function fn_can_enroll (
    p_student_id in students.student_id%type,
    p_course_id  in courses.course_id%type
) return varchar2 is
-- ====================================================================
-- function: fn_can_enroll
-- purpose : evaluates compliance with all registration business rules
-- params  : p_student_id in number, p_course_id in number
-- returns : 'ok' or the first specific rule failure message found
-- rules   : r1, r2, r3, r4
-- ====================================================================
    v_status       students.status%type;
    v_gpa          students.gpa%type;
    v_course_code  courses.course_code%type;
    v_count        number;
    v_seats        number;
begin
    -- validate student existence and active status (r1)
    begin
        select status, gpa
        into v_status, v_gpa
        from students
        where student_id = p_student_id;
    exception
        when no_data_found then
            return 'student not found';
    end;

    if v_status != 'active' then
        return 'student not active';
    end if;

    -- validate course existence
    begin
        select course_code
        into v_course_code
        from courses
        where course_id = p_course_id;
    exception
        when no_data_found then
            return 'course not found';
    end;

    -- check duplicate enrollment (r2)
    select count(*)
    into v_count
    from enrollments
    where student_id = p_student_id
      and course_id = p_course_id
      and status = 'active';

    if v_count > 0 then
        return 'already enrolled';
    end if;

    -- check capacity limits (r3)
    v_seats := fn_seats_left(p_course_id);

    if v_seats <= 0 then
        return 'course full';
    end if;

    -- check post-graduate/500-level academic requirement (r4)
    if substr(v_course_code, 3, 1) = '5'
       and (v_gpa < 3.0 or v_gpa is null) then
        return 'gpa too low';
    end if;

    return 'ok';
end fn_can_enroll;
/

-- verification select block to confirm functions operate correctly in standard sql queries
select 
    course_code, 
    fn_seats_left(course_id) as initial_seats_left 
from courses 
where rownum <= 3;