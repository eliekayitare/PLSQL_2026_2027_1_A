-- =============================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared helper functions (grades, rounding, names, seats, money)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Rugema Bill Gates | ID: 28293
-- No function changes data, so all of them can be used in a SELECT (R9)
-- =============================================
create or replace package reg_util_pkg is

  function letter_grade(p_score in number) return varchar2;

  function round_score(p_score in number) return number;

  -- how Oracle knows which version to run (overloading):
  -- at compile time Oracle looks at the number and the datatype of the
  -- arguments in the call and picks the version that matches.
  -- student_name(1001) has one NUMBER argument, so version 1 runs;
  -- student_name('ann', 'KING') has two VARCHAR2 arguments, so version 2 runs.
  -- seats_left(103) -> NUMBER version, seats_left('CS202') -> VARCHAR2 version.
  -- two versions that both take a single NUMBER would have the same signature,
  -- so a call like seats_left(103) would match both and Oracle would give
  -- PLS-00307 (too many declarations match) - it can not choose between them.
  function student_name(p_student_id in number) return varchar2;
  function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2;

  function seats_left(p_course_id in number) return number;
  function seats_left(p_course_code in varchar2) return number;

  function format_rwf(p_amount in number) return varchar2;

end reg_util_pkg;
/

create or replace package body reg_util_pkg is

  -- =============================================
  -- FUNCTION: letter_grade
  -- Purpose : converts a score to a letter grade, NULL for a NULL score
  -- Params  : p_score IN NUMBER
  -- Rules   : R6
  -- =============================================
  function letter_grade(p_score in number) return varchar2 is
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


  -- =============================================
  -- FUNCTION: round_score
  -- Purpose : rounds a score to the nearest step (0.5)
  -- Params  : p_score IN NUMBER
  -- Rules   : R5
  -- =============================================
  function round_score(p_score in number) return number is
  begin
    -- divide by the step, round to a whole number, multiply back: 87.3 -> 87.5
    return round(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
  end round_score;


  -- =============================================
  -- FUNCTION: student_name (version 1, by id)
  -- Purpose : first and last name of a student, 'Unknown student' if no such id
  -- Params  : p_student_id IN NUMBER
  -- =============================================
  function student_name(p_student_id in number) return varchar2 is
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
  end student_name;


  -- =============================================
  -- FUNCTION: student_name (version 2, from two parts)
  -- Purpose : builds the name from two parts, trimmed and in proper case
  -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
  -- =============================================
  function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2 is
  begin
    return initcap(trim(p_first_name)) || ' ' || initcap(trim(p_last_name));
  end student_name;


  -- =============================================
  -- FUNCTION: seats_left (version 1, by id)
  -- Purpose : max_students minus Active enrollments, NULL if no such course
  -- Params  : p_course_id IN NUMBER
  -- Rules   : R3
  -- =============================================
  function seats_left(p_course_id in number) return number is
    v_max   courses.max_students%type;
    v_taken number;
  begin
    select max_students
    into v_max
    from courses
    where course_id = p_course_id;

    select count(*)
    into v_taken
    from enrollments
    where course_id = p_course_id
    and status = reg_constants_pkg.c_enrollment_active;

    return v_max - v_taken;
  exception
    when no_data_found then
      return null;
  end seats_left;


  -- =============================================
  -- FUNCTION: seats_left (version 2, by course code)
  -- Purpose : same result found by course code, it calls version 1
  -- Params  : p_course_code IN VARCHAR2
  -- Rules   : R3
  -- =============================================
  function seats_left(p_course_code in varchar2) return number is
    v_course_id courses.course_id%type;
  begin
    select course_id
    into v_course_id
    from courses
    where course_code = p_course_code;

    -- v_course_id is a NUMBER, so this calls version 1
    return seats_left(v_course_id);
  exception
    when no_data_found then
      return null;
  end seats_left;


  -- =============================================
  -- FUNCTION: format_rwf
  -- Purpose : amount as text, e.g. 'RWF 1,500,000'
  -- Params  : p_amount IN NUMBER
  -- =============================================
  function format_rwf(p_amount in number) return varchar2 is
  begin
    if p_amount is null then
      return null;
    end if;

    -- the third argument fixes the separators so the result is the same on every setup
    return 'RWF ' || to_char(p_amount, 'FM999,999,999,990',
                             'NLS_NUMERIC_CHARACTERS=''.,''');
  end format_rwf;

end reg_util_pkg;
/


-- one select that calls every function on real rows
select s.student_id,
       reg_util_pkg.student_name(s.student_id) as student_name,
       reg_util_pkg.student_name(s.first_name, s.last_name) as name_from_parts,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id) as seats_by_id,
       reg_util_pkg.seats_left(c.course_code) as seats_by_code,
       e.score,
       reg_util_pkg.round_score(e.score + 0.3) as score_plus_03_rounded,
       reg_util_pkg.letter_grade(e.score) as letter,
       reg_util_pkg.format_rwf(c.credits * 150000) as credits_cost
from enrollments e
join students s on s.student_id = e.student_id
join courses c on c.course_id = e.course_id
where e.enrollment_id <= 6
order by e.enrollment_id;
