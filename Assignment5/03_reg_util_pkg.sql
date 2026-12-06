-- =====================================================================
-- 03_reg_util_pkg.sql  (Phase 2)
-- =====================================================================
set serveroutput on size unlimited

-- =====================================================================
-- PACKAGE : reg_util_pkg
-- Purpose : small read-only helper functions shared by registrar_pkg
--           and report_pkg. Every parameter is IN and no function
--           changes data, so all of them can be called inside SELECT.
-- Public  : letter_grade(p_score)
--           round_score(p_score)
--           student_name(p_student_id)
--           student_name(p_first_name, p_last_name)
--           seats_left(p_course_id)
--           seats_left(p_course_code)
--           format_rwf(p_amount)
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
--
-- How Oracle picks the right overloaded version:
--   When a call is compiled, Oracle looks at every subprogram with
--   that name in the package and compares the actual arguments with
--   each formal parameter list: first the number of arguments, then
--   their datatype family, (and with named notation, the parameter
--   names). The one version that matches is chosen at compile time.
--     student_name(1001)            -> one argument   -> ID version
--     student_name('ann', 'lee')    -> two arguments  -> name version
--     seats_left(103)               -> NUMBER family  -> ID version
--     seats_left('CS202')           -> CHAR family    -> code version
--
-- Why two versions that both take one NUMBER would not work:
--   Oracle can only tell overloads apart by the number, order or
--   datatype family of their parameters. Two functions such as
--   seats_left(p_course_id NUMBER) and seats_left(p_max NUMBER) look
--   the same to the compiler (NUMBER, INTEGER and PLS_INTEGER are all
--   the same family, and the return type does not count). The spec
--   itself may compile, but every call like seats_left(103) fails
--   with PLS-00307 "too many declarations of 'SEATS_LEFT' match this
--   call", because Oracle cannot decide which one is meant.
-- =====================================================================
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

  -- -------------------------------------------------------------------
  -- letter_grade
  -- Purpose : converts a score to its letter grade
  -- Params  : p_score IN NUMBER
  -- Returns : 'A' to 'F', or NULL when p_score is NULL
  -- Rules   : R6
  -- -------------------------------------------------------------------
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

  -- -------------------------------------------------------------------
  -- round_score
  -- Purpose : rounds a score to the nearest step (0.5)
  -- Params  : p_score IN NUMBER
  -- Returns : the rounded score, NULL when p_score is NULL
  -- Rules   : R5
  -- -------------------------------------------------------------------
  function round_score (p_score in number) return number is
  begin
    return round(p_score / reg_constants_pkg.c_round_step)
           * reg_constants_pkg.c_round_step;
  end round_score;

  -- -------------------------------------------------------------------
  -- student_name (by ID)
  -- Purpose : looks up a student and returns the formatted full name
  -- Params  : p_student_id IN NUMBER
  -- Returns : 'First Last', or 'Unknown student' if the ID is missing
  -- Rules   : none (reuses the name version for the formatting)
  -- -------------------------------------------------------------------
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

  -- -------------------------------------------------------------------
  -- student_name (by first and last name)
  -- Purpose : trims both names and puts them in proper case
  -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
  -- Returns : 'First Last'
  -- Rules   : none
  -- -------------------------------------------------------------------
  function student_name (p_first_name in varchar2,
                         p_last_name  in varchar2) return varchar2 is
  begin
    return trim(initcap(trim(p_first_name)) || ' ' || initcap(trim(p_last_name)));
  end student_name;

  -- -------------------------------------------------------------------
  -- seats_left (by course ID)
  -- Purpose : free seats in a course
  -- Params  : p_course_id IN NUMBER
  -- Returns : max_students minus Active enrollments,
  --           NULL if the course does not exist
  -- Rules   : R3
  -- -------------------------------------------------------------------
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

  -- -------------------------------------------------------------------
  -- seats_left (by course code)
  -- Purpose : finds the course_id for a code, then calls the ID version
  --           so the seat calculation exists only once
  -- Params  : p_course_code IN VARCHAR2
  -- Returns : free seats, NULL if the code does not exist
  -- Rules   : R3
  -- -------------------------------------------------------------------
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

  -- -------------------------------------------------------------------
  -- format_rwf
  -- Purpose : formats an amount as money text, e.g. 'RWF 1,500,000'
  -- Params  : p_amount IN NUMBER
  -- Returns : the text, NULL when p_amount is NULL
  -- Rules   : R10 (display of tuition)
  -- -------------------------------------------------------------------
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

-- ---------------------------------------------------------------------
-- Test: one query that calls every function on real rows.
-- (Package constants cannot be used directly in SQL on Oracle 21c,
--  so the tuition rate is written out here, in the test only.)
-- ---------------------------------------------------------------------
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

-- edge cases: unknown IDs, untidy names, NULL score
select reg_util_pkg.student_name(9999)                 as unknown_student,
       reg_util_pkg.student_name('  aLICE ', ' smITH') as tidy_name,
       reg_util_pkg.seats_left(999)                    as no_course_id,
       reg_util_pkg.seats_left('XX999')                as no_course_code,
       reg_util_pkg.letter_grade(null)                 as null_grade,
       reg_util_pkg.round_score(87.3)                  as round_87_3,
       reg_util_pkg.format_rwf(1500000)                as money
  from dual;
