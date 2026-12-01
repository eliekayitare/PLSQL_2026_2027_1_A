-- ===========================================
-- package : reg_util_pkg
-- purpose : shared grade, score rounding, student name and seat utilities
-- rules   : r3, r5, r6, r7
-- public  : letter_grade, round_score, student_name, seats_left, student_average, format_rwf
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

create or replace package reg_util_pkg as
function letter_grade(p_score in number)
return varchar2;
function round_score(p_score in number)
return number;
function student_name(p_student_id in number)
return varchar2;
function student_name(p_first_name in varchar2,p_last_name in varchar2)
return varchar2;
function seats_left(p_course_id in number)
return number;
function seats_left(p_course_code in varchar2)
return number;
function format_rwf(p_amount in number)
return varchar2;
end reg_util_pkg;
/
create or replace package body reg_util_pkg as
function letter_grade(p_score in number)
return varchar2 is
begin
    if p_score is null then
        return null;
    elsif p_score>=reg_constants_pkg.c_grade_a then
        return 'A';
    elsif p_score>=reg_constants_pkg.c_grade_b then
        return 'B';
    elsif p_score>=reg_constants_pkg.c_grade_c then
        return 'C';
    elsif p_score>=reg_constants_pkg.c_grade_d then
        return 'D';
    else
        return 'F';
    end if;
end;
function round_score(p_score in number)
return number is
begin
    if p_score is null then
        return null;
    end if;
return round(p_score/reg_constants_pkg.c_rounding_step)*reg_constants_pkg.c_rounding_step;
end;
function student_name(p_student_id in number)
return varchar2 is v varchar2(201);
begin
    select first_name||' '||last_name
    into v
    from students
    where student_id=p_student_id;
    return v;
exception
when no_data_found then
return 'Unknown student';
end;
function student_name(p_first_name in varchar2,p_last_name in varchar2)
return varchar2 is
begin
    return initcap(trim(p_first_name)||' '||trim(p_last_name));
end;
function seats_left(p_course_id in number)
return number is cap number;
taken number;
begin
    select max_students
    into cap
    from courses
    where course_id=p_course_id;
    select count(*)
    into taken
    from enrollments
    where course_id=p_course_id and status='Active';
    return cap-taken;
exception
when no_data_found then
return null;
end;
function seats_left(p_course_code in varchar2)
return number is id number;
begin
    select course_id
    into id
    from courses
    where upper(course_code)=upper(trim(p_course_code));
    return seats_left(id);
exception
when no_data_found then
return null;
end;
function format_rwf(p_amount in number)
return varchar2 is
begin
    return
    case
    when p_amount is null then
    null
else
    'RWF '||to_char(p_amount,'FM999G999G999G990') end;
end;
end reg_util_pkg;
/

-- overload resolution uses argument type and count; identical NUMBER signatures are ambiguous.
select course_code,reg_util_pkg.letter_grade(87.3),reg_util_pkg.round_score(87.3),
reg_util_pkg.seats_left(course_id),reg_util_pkg.seats_left(course_code)
from courses
where rownum<=5;
select student_id,reg_util_pkg.student_name(student_id),
reg_util_pkg.student_name(first_name,last_name)
from students
where rownum<=5;
select reg_util_pkg.format_rwf(1500000)
from dual;
