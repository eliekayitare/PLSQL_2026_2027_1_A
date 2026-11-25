-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only functions, usable in SQL (R3, R5, R6, R10)
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================
-- Overloading: student_name and seats_left each have two versions with
-- the same name. When a call is compiled, Oracle compares the actual
-- parameters with each version: how many there are, their order and
-- their datatype family. student_name(1001) has one NUMBER, so version 1
-- runs; student_name('Alice', 'Johnson') has two VARCHAR2, so version 2
-- runs. seats_left(103) passes a NUMBER and seats_left('CS202') passes a
-- VARCHAR2, so each call matches only one version.
-- Two versions that both take a single NUMBER parameter would not work:
-- a call such as seats_left(103) would match both, Oracle could not
-- choose, and the call would fail with PLS-00307 (too many declarations
-- match this call). Versions must differ in the number, order or
-- datatype family of their parameters; a different return type alone
-- is not enough.
-- ===========================================
create or replace package reg_util_pkg
is
    function letter_grade(p_score in number) return varchar2;

    function round_score(p_score in number) return number;

    function student_name(p_student_id in number) return varchar2;

    function student_name(p_first_name in varchar2,
                          p_last_name  in varchar2) return varchar2;

    function seats_left(p_course_id in number) return number;

    function seats_left(p_course_code in varchar2) return number;

    function format_rwf(p_amount in number) return varchar2;
end reg_util_pkg;
/

create or replace package body reg_util_pkg
is
    -- -------------------------------------------
    -- FUNCTION : letter_grade
    -- Purpose  : letter grade for a score, NULL for a NULL score
    -- Params   : p_score (IN) the score
    -- Rules    : R6
    -- -------------------------------------------
    function letter_grade(p_score in number) return varchar2
    is
    begin
        return case
                   when p_score is null then null
                   when p_score >= reg_constants_pkg.c_grade_a then 'A'
                   when p_score >= reg_constants_pkg.c_grade_b then 'B'
                   when p_score >= reg_constants_pkg.c_grade_c then 'C'
                   when p_score >= reg_constants_pkg.c_grade_d then 'D'
                   else 'F'
               end;
    end letter_grade;

    -- -------------------------------------------
    -- FUNCTION : round_score
    -- Purpose  : score rounded to the nearest step (0.5)
    -- Params   : p_score (IN) the score to round
    -- Rules    : R5
    -- -------------------------------------------
    function round_score(p_score in number) return number
    is
    begin
        return round(p_score / reg_constants_pkg.c_score_step) * reg_constants_pkg.c_score_step;
    end round_score;

    -- -------------------------------------------
    -- FUNCTION : student_name (version 1)
    -- Purpose  : first and last name of a student, or 'Unknown student'
    -- Params   : p_student_id (IN) the student
    -- Rules    : none (uses version 2 to build the name)
    -- -------------------------------------------
    function student_name(p_student_id in number) return varchar2
    is
        v_first_name STUDENTS.first_name%type;
        v_last_name  STUDENTS.last_name%type;
    begin
        select first_name, last_name
        into v_first_name, v_last_name
        from STUDENTS
        where student_id = p_student_id;

        return student_name(v_first_name, v_last_name);
    exception
        when no_data_found then
            return 'Unknown student';
    end student_name;

    -- -------------------------------------------
    -- FUNCTION : student_name (version 2)
    -- Purpose  : full name built from two parts, trimmed, proper case
    -- Params   : p_first_name (IN), p_last_name (IN)
    -- Rules    : none
    -- -------------------------------------------
    function student_name(p_first_name in varchar2,
                          p_last_name  in varchar2) return varchar2
    is
    begin
        return trim(initcap(trim(p_first_name)) || ' ' || initcap(trim(p_last_name)));
    end student_name;

    -- -------------------------------------------
    -- FUNCTION : seats_left (version 1)
    -- Purpose  : max_students minus Active enrollments, NULL if no course
    -- Params   : p_course_id (IN) the course
    -- Rules    : R3
    -- -------------------------------------------
    function seats_left(p_course_id in number) return number
    is
        v_max_students COURSES.max_students%type;
        v_active       number;
    begin
        select max_students
        into v_max_students
        from COURSES
        where course_id = p_course_id;

        select count(*)
        into v_active
        from ENROLLMENTS
        where course_id = p_course_id
        and status = reg_constants_pkg.c_enrollment_active;

        return v_max_students - v_active;
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- -------------------------------------------
    -- FUNCTION : seats_left (version 2)
    -- Purpose  : same as version 1, course found by its code
    -- Params   : p_course_code (IN) the course code, e.g. 'CS202'
    -- Rules    : R3 (calculation done by version 1)
    -- -------------------------------------------
    function seats_left(p_course_code in varchar2) return number
    is
        v_course_id COURSES.course_id%type;
    begin
        select course_id
        into v_course_id
        from COURSES
        where course_code = p_course_code;

        return seats_left(v_course_id);
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- -------------------------------------------
    -- FUNCTION : format_rwf
    -- Purpose  : amount as text, e.g. 'RWF 1,500,000'
    -- Params   : p_amount (IN) the amount
    -- Rules    : R10 (display of tuition)
    -- -------------------------------------------
    function format_rwf(p_amount in number) return varchar2
    is
    begin
        if p_amount is null then
            return null;
        end if;

        return 'RWF ' || to_char(p_amount, 'fm999,999,999,990');
    end format_rwf;
end reg_util_pkg;
/

set linesize 250
set pagesize 100
column name_by_id format a20
column name_by_parts format a20
column letter format a6
column course_tuition format a15
column unknown_student format a16
column cleaned_name format a16
column null_grade format a10
column money format a15

select object_name, object_type, status
from user_objects
where object_name = 'REG_UTIL_PKG'
order by object_type;

select e.enrollment_id,
       reg_util_pkg.student_name(e.student_id) as name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) as name_by_parts,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id) as seats_by_id,
       reg_util_pkg.seats_left(c.course_code) as seats_by_code,
       e.score,
       reg_util_pkg.round_score(e.score) as rounded_score,
       reg_util_pkg.letter_grade(e.score) as letter,
       reg_util_pkg.format_rwf(c.credits * 150000) as course_tuition
from ENROLLMENTS e
join STUDENTS s
    on s.student_id = e.student_id
join COURSES c
    on c.course_id = e.course_id
where e.student_id between 1001 and 1003
order by e.enrollment_id;

select reg_util_pkg.student_name(9999) as unknown_student,
       reg_util_pkg.student_name('  aLICE ', ' joHNSON  ') as cleaned_name,
       reg_util_pkg.seats_left(999) as no_course_id,
       reg_util_pkg.seats_left('XX999') as no_course_code,
       reg_util_pkg.letter_grade(null) as null_grade,
       reg_util_pkg.round_score(87.3) as rounded,
       reg_util_pkg.format_rwf(1500000) as money
from dual;
