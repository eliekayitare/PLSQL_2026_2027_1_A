-- ===========================================
-- Script : 02_functions.sql
-- Purpose : Phase 1 - helper functions for the Auca registrar module
-- Auca - INSY 8311 Assignment 4
-- ===========================================

-- ===========================================
-- Function: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score in number
-- Returns : varchar2 (a-f), or null when p_score is null
-- Rules   : r6
-- ===========================================
create or replace function fn_letter_grade (p_score in number)
return varchar2 is
begin
    if p_score is null then
        return null;
    elsif p_score >= 90 then
        return 'A';
    elsif p_score >= 80 then
        return 'B';
    elsif p_score >= 70 then
        return 'C';
    elsif p_score >= 60 then
        return 'D';
    else
        return 'F';
    end if;
end;
/

-- ===========================================
-- Function: fn_student_name
-- Purpose : gets full name of a student or 'unknown student' if id not found
-- Params  : p_student_id in number
-- Returns : varchar2
-- Rules   : none (helper)
-- ===========================================
create or replace function fn_student_name (p_student_id in students.student_id%type)
return varchar2 is
    v_name varchar2(100);
begin
    select first_name || ' ' || last_name into v_name
    from students
    where student_id = p_student_id;
    
    return v_name;
exception
    when no_data_found then
        return 'unknown student';
end;
/

-- ===========================================
-- function: fn_seats_left
-- purpose : calculates max_students minus active enrollments
-- params  : p_course_id in number
-- returns : number, or null if course does not exist
-- rules   : r3
-- ===========================================
create or replace function fn_seats_left (p_course_id in courses.course_id%type)
return number is
    v_max number;
    v_active number;
begin
    select max_students into v_max
    from courses
    where course_id = p_course_id;
    
    select count(*) into v_active
    from enrollments
    where course_id = p_course_id
      and status = 'Active';
      
    return v_max - v_active;
exception
    when no_data_found then
        return null;
end;
/

-- ===========================================
-- function: fn_student_average
-- purpose : calculates average of student's graded scores rounded to 2 decimals
-- params  : p_student_id in number
-- returns : number, or null if nothing graded
-- rules   : r7
-- ===========================================
create or replace function fn_student_average (p_student_id in students.student_id%type)
return number is
    v_avg number;
begin
    select round(avg(score), 2) into v_avg
    from enrollments
    where student_id = p_student_id
      and score is not null;
      
    return v_avg;
end;
/

-- ===========================================
-- function: fn_can_enroll
-- purpose : checks if a student can enroll in a course based on business rules
-- params  : p_student_id in number, p_course_id in number
-- returns : varchar2 ('ok' or specific error message)
-- rules   : r1, r2, r3, r4
-- ===========================================
create or replace function fn_can_enroll (
    p_student_id in students.student_id%type,
    p_course_id in courses.course_id%type
) return varchar2 is
    v_status students.status%type;
    v_count number;
    v_seats number;
    v_course_code courses.course_code%type;
    v_gpa students.gpa%type;
    v_num_pos number;
    v_first_num char(1);
begin
    begin
        select status, nvl(gpa, 0) into v_status, v_gpa
        from students
        where student_id = p_student_id;
    exception
        when no_data_found then
            return 'STUDENT NOT FOUND';
    end;
    
    if v_status != 'Active' then
        return 'STUDENT NOT ACTIVE';
    end if;
    
    begin
        select course_code into v_course_code
        from courses
        where course_id = p_course_id;
    exception
        when no_data_found then
            return 'COURSE NOT FOUND';
    end;
    
    select count(*) into v_count
    from enrollments
    where student_id = p_student_id
      and course_id = p_course_id;
      
    if v_count > 0 then
        return 'ALREADY ENROLLED';
    end if;
    
    v_seats := fn_seats_left(p_course_id);
    if v_seats is not null and v_seats <= 0 then
        return 'COURSE FULL';
    end if;
    
    v_num_pos := regexp_instr(v_course_code, '[0-9]');
    if v_num_pos > 0 then
        v_first_num := substr(v_course_code, v_num_pos, 1);
        if v_first_num = '5' and v_gpa < 3.0 then
            return 'GPA TOO LOW';
        end if;
    end if;
    
    return 'OK';
end;
/

-- ===========================================
-- Test select statement to prove helper functions work inside sql
-- ===========================================
select 
    c.course_code,
    fn_seats_left(c.course_id) as seats_left,
    s.student_id,
    fn_student_name(s.student_id) as student_fullname,
    fn_student_average(s.student_id) as student_avg_score,
    fn_can_enroll(s.student_id, c.course_id) as enrollment_check
from courses c, students s
where rownum <= 5;