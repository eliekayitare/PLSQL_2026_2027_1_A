set serveroutput on size unlimited

-- PACKAGE : reg_util_pkg
-- Purpose : small helper functions; they only read data, so they work in SELECT
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
--
-- Overloading: Oracle picks the version by looking at the call:
-- how many values are passed and what type they are.
--   student_name(1001)        one number  -> ID version
--   student_name('Ann','Lee') two texts   -> name version
--   seats_left(103)           a number    -> ID version
--   seats_left('CS202')       a text      -> code version
-- Two versions that both take one NUMBER look the same to Oracle,
-- so it cannot choose between them and the call fails (PLS-00307).
create or replace package reg_util_pkg is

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

create or replace package body reg_util_pkg is

  -- Purpose: turns a score into a letter grade (NULL score gives NULL)
  -- Params : p_score
  -- Rules  : R6
  function letter_grade (p_score in number) return varchar2 is
  begin
    return case
             when p_score is null                         then null
             when p_score >= reg_constants_pkg.c_grade_a_min then reg_constants_pkg.c_grade_a
             when p_score >= reg_constants_pkg.c_grade_b_min then reg_constants_pkg.c_grade_b
             when p_score >= reg_constants_pkg.c_grade_c_min then reg_constants_pkg.c_grade_c
             when p_score >= reg_constants_pkg.c_grade_d_min then reg_constants_pkg.c_grade_d
             else reg_constants_pkg.c_grade_f
           end;
  end letter_grade;

  -- Purpose: rounds a score to the nearest 0.5
  -- Params : p_score
  -- Rules  : R5
  function round_score (p_score in number) return number is
  begin
    return round(p_score / reg_constants_pkg.c_round_step)
           * reg_constants_pkg.c_round_step;
  end round_score;

  -- Purpose: returns the student's full name, or 'Unknown student'
  -- Params : p_student_id
  -- Rules  : none
  function student_name (p_student_id in number) return varchar2 is
    v_first students.first_name%type;
    v_last  students.last_name%type;
  begin
    select first_name, last_name
      into v_first, v_last
      from students
     where student_id = p_student_id;

    return student_name(v_first, v_last);
  exception
    when no_data_found then
      return reg_constants_pkg.c_unknown_student;
  end student_name;

  -- Purpose: trims the names and puts them in proper case
  -- Params : p_first_name, p_last_name
  -- Rules  : none
  function student_name (p_first_name in varchar2,
                         p_last_name  in varchar2) return varchar2 is
  begin
    return trim(initcap(trim(p_first_name)) || ' ' || initcap(trim(p_last_name)));
  end student_name;

  -- Purpose: free seats in a course (NULL if the course does not exist)
  -- Params : p_course_id
  -- Rules  : R3
  function seats_left (p_course_id in number) return number is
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
       and status    = reg_constants_pkg.c_enroll_active;

    return v_max - v_active;
  exception
    when no_data_found then
      return null;
  end seats_left;

  -- Purpose: finds the course ID from the code, then calls the ID version
  -- Params : p_course_code
  -- Rules  : R3
  function seats_left (p_course_code in varchar2) return number is
    v_course_id courses.course_id%type;
  begin
    select course_id
      into v_course_id
      from courses
     where course_code = upper(trim(p_course_code));

    return seats_left(v_course_id);
  exception
    when no_data_found then
      return null;
  end seats_left;

  -- Purpose: shows an amount as text, e.g. RWF 1,500,000
  -- Params : p_amount
  -- Rules  : R10
  function format_rwf (p_amount in number) return varchar2 is
  begin
    if p_amount is null then
      return null;
    end if;

    return reg_constants_pkg.c_currency || ' '
           || to_char(p_amount,
                      reg_constants_pkg.c_money_format,
                      reg_constants_pkg.c_money_nls);
  end format_rwf;

end reg_util_pkg;
/

show errors package body reg_util_pkg

select e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)               as name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)  as name_by_names,
       c.course_code,
       e.score,
       reg_util_pkg.round_score(e.score)                     as rounded_score,
       reg_util_pkg.letter_grade(e.score)                    as letter_grade,
       reg_util_pkg.seats_left(c.course_id)                  as seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                as seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)           as course_tuition
  from enrollments e
  join students    s on s.student_id = e.student_id
  join courses     c on c.course_id  = e.course_id
 order by e.enrollment_id
 fetch first 15 rows only;

select reg_util_pkg.student_name(9999)                 as unknown_student,
       reg_util_pkg.student_name('  aLICE ', ' smITH') as tidy_name,
       reg_util_pkg.seats_left(999)                    as no_course_id,
       reg_util_pkg.seats_left('XX999')                as no_course_code,
       reg_util_pkg.letter_grade(null)                 as null_grade,
       reg_util_pkg.round_score(87.3)                  as round_87_3,
       reg_util_pkg.format_rwf(1500000)                as money
  from dual;
