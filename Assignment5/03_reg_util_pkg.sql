-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared helper functions used by registrar_pkg and report_pkg
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Kelly Tuyisenge | ID: 28417
-- ===========================================
-- Overloading note:
-- Oracle picks the version of student_name or seats_left at compile time
-- by looking at the number, order and datatypes of the arguments in the call.
-- student_name(1001) matches the NUMBER version, student_name('ann', 'lee')
-- matches the two-VARCHAR2 version. seats_left(103) runs the NUMBER version
-- and seats_left('CS202') runs the VARCHAR2 version.
-- Two versions that both take a single NUMBER parameter would not work:
-- their parameter lists would be identical, so Oracle could not tell which
-- one to call. A different parameter name or return type does not count.
create or replace package reg_util_pkg
is
    function letter_grade (p_score in number) return varchar2;
    function round_score (p_score in number) return number;

    function student_name (p_student_id in number) return varchar2;
    function student_name (p_first_name in varchar2,
                           p_last_name  in varchar2) return varchar2;

    function seats_left (p_course_id in number) return number;
    function seats_left (p_course_code in varchar2) return number;

    function format_rwf (p_amount in number) return varchar2;
end reg_util_pkg;
/

create or replace package body reg_util_pkg
is
    -- -------------------------------------------------
    -- letter_grade
    -- Purpose : convert a score to a letter grade
    -- Param   : p_score - the score (null gives null)
    -- Rules   : R6 (boundaries come from reg_constants_pkg)
    -- -------------------------------------------------
    function letter_grade (p_score in number) return varchar2
    is
    begin
        return case
                   when p_score is null then null
                   when p_score >= reg_constants_pkg.c_grade_a_min then 'A'
                   when p_score >= reg_constants_pkg.c_grade_b_min then 'B'
                   when p_score >= reg_constants_pkg.c_grade_c_min then 'C'
                   when p_score >= reg_constants_pkg.c_grade_d_min then 'D'
                   else 'F'
               end;
    end letter_grade;

    -- -------------------------------------------------
    -- round_score
    -- Purpose : round a score to the nearest rounding step
    -- Param   : p_score - the score (null gives null)
    -- Rules   : R5
    -- -------------------------------------------------
    function round_score (p_score in number) return number
    is
    begin
        if p_score is null then
            return null;
        end if;
        return round(p_score / reg_constants_pkg.c_score_step)
               * reg_constants_pkg.c_score_step;
    end round_score;

    -- -------------------------------------------------
    -- student_name (version 1)
    -- Purpose : first and last name of a student found by id
    -- Param   : p_student_id - the student id
    -- Rules   : returns 'Unknown student' when the id does not exist
    -- -------------------------------------------------
    function student_name (p_student_id in number) return varchar2
    is
        v_name varchar2(120);
    begin
        select first_name || ' ' || last_name
        into v_name
        from students
        where student_id = p_student_id;

        return v_name;
    exception
        when no_data_found then
            return 'Unknown student';
    end student_name;

    -- -------------------------------------------------
    -- student_name (version 2)
    -- Purpose : build the same name from two parts, trimmed, proper case
    -- Param   : p_first_name, p_last_name
    -- -------------------------------------------------
    function student_name (p_first_name in varchar2,
                           p_last_name  in varchar2) return varchar2
    is
    begin
        return initcap(trim(p_first_name)) || ' ' || initcap(trim(p_last_name));
    end student_name;

    -- -------------------------------------------------
    -- seats_left (version 1)
    -- Purpose : max_students minus active enrollments for a course
    -- Param   : p_course_id - the course id
    -- Rules   : R3; returns null when the course does not exist
    -- -------------------------------------------------
    function seats_left (p_course_id in number) return number
    is
        v_max    number;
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
          and status = reg_constants_pkg.c_enroll_status_active;

        return v_max - v_active;
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- -------------------------------------------------
    -- seats_left (version 2)
    -- Purpose : same as version 1, found by course code
    -- Param   : p_course_code - for example 'CS202'
    -- Rules   : calls version 1, so the calculation exists only once
    -- -------------------------------------------------
    function seats_left (p_course_code in varchar2) return number
    is
        v_course_id number;
    begin
        -- max() returns null (and no error) when the code does not exist
        select max(course_id)
        into v_course_id
        from courses
        where upper(course_code) = upper(trim(p_course_code));

        return seats_left(v_course_id);
    end seats_left;

    -- -------------------------------------------------
    -- format_rwf
    -- Purpose : format an amount as text, for example 'RWF 1,500,000'
    -- Param   : p_amount - the amount (null gives null)
    -- -------------------------------------------------
    function format_rwf (p_amount in number) return varchar2
    is
    begin
        if p_amount is null then
            return null;
        end if;
        return 'RWF ' || to_char(p_amount, 'FM999,999,999,999,990');
    end format_rwf;
end reg_util_pkg;
/

show errors package reg_util_pkg
show errors package body reg_util_pkg

select object_name, object_type, status
from user_objects
where object_name = 'REG_UTIL_PKG'
order by object_type;

-- proof that every function works inside a select, on real rows
select e.enrollment_id,
       e.score,
       reg_util_pkg.round_score(e.score)                    as rounded_score,
       reg_util_pkg.letter_grade(e.score)                   as letter,
       reg_util_pkg.student_name(s.student_id)              as name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) as name_by_parts,
       reg_util_pkg.seats_left(c.course_id)                 as seats_by_id,
       reg_util_pkg.seats_left(c.course_code)               as seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)          as tuition_text
from enrollments e
join students s on s.student_id = e.student_id
join courses c  on c.course_id  = e.course_id
where rownum <= 10;
