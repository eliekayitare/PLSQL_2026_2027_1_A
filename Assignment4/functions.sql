-- phase 1: helper functions

-- purpose: convert a numeric score into a letter grade
-- parameter: p_score (in) - score from 0 to 100
-- return: A, B, C, D, F, or null for an invalid score
create or replace function fn_letter_grade (
    p_score in number
)
return varchar2
as
begin
    if p_score is null or p_score < 0 or p_score > 100 then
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
create or replace function fn_student_name (
    p_student_id in number
)
return varchar2
as
    v_name varchar2(201);
begin
    select first_name || ' ' || last_name
    into v_name
    from students
    where student_id = p_student_id;

    return v_name;
exception
    when no_data_found then
        return 'Unknown student';
end;
/

create or replace function fn_seats_left (
    p_course_id in number
)
return number
as
    v_capacity number;
    v_enrolled number;
begin
    select max_students
    into v_capacity
    from courses
    where course_id = p_course_id;

    select count(*)
    into v_enrolled
    from enrollments
    where course_id = p_course_id
      and status = 'Active';

    return v_capacity - v_enrolled;
exception
    when no_data_found then
        return null;
end;
/
create or replace function fn_student_average (
    p_student_id in number
)
return number
as
    v_average number;
begin
    select round(avg(score), 2)
    into v_average
    from enrollments
    where student_id = p_student_id
      and score is not null;

    return v_average;
end;
/

create or replace function fn_can_enroll (
    p_student_id in number,
    p_course_id in number
)
return varchar2
as
    v_status students.status%type;
    v_gpa students.gpa%type;
    v_course_code courses.course_code%type;
    v_existing number;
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

    if v_status is null or v_status <> 'Active' then
        return 'STUDENT NOT ACTIVE';
    end if;

    begin
        select course_code
        into v_course_code
        from courses
        where course_id = p_course_id;
    exception
        when no_data_found then
            return 'COURSE NOT FOUND';
    end;

    select count(*)
    into v_existing
    from enrollments
    where student_id = p_student_id
      and course_id = p_course_id;

    if v_existing > 0 then
        return 'ALREADY ENROLLED';
    end if;

    if fn_seats_left(p_course_id) <= 0 then
        return 'COURSE FULL';
    end if;

    if regexp_like(v_course_code, '^[[:alpha:]]+5[[:digit:]]{2}$')
       and (v_gpa is null or v_gpa < 3) then
        return 'GPA TOO LOW';
    end if;

    return 'OK';
end;
/

-- check that all five functions compiled successfully
select object_name, status
from user_objects
where object_type = 'FUNCTION'
  and object_name in (
      'FN_LETTER_GRADE',
      'FN_STUDENT_NAME',
      'FN_SEATS_LEFT',
      'FN_STUDENT_AVERAGE',
      'FN_CAN_ENROLL'
  )
order by object_name;
