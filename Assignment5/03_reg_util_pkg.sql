-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : reusable utility functions for the registrar module -
--           grade lettering, score rounding, student name lookup,
--           seat availability and currency formatting
-- Public  : letter_grade, round_score,
--           student_name (2 versions: by ID / from first + last name),
--           seats_left (2 versions: by course ID / by course code),
--           format_rwf
-- Depends : reg_constants_pkg (grade thresholds, rounding step,
--           active status values)
-- Rules   : R3, R5, R6
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
create or replace package reg_util_pkg is

  function letter_grade(p_score in number) return varchar2;

  function round_score(p_score in number) return number;

  -- ---------------------------------------------------------------
  -- Overloading note (required explanation)
  -- Oracle tells overloaded functions apart by the *number* and
  -- *compatible data types* of their parameters - not by parameter
  -- names or return types. At compile time it inspects each call and
  -- picks the version whose signature matches:
  --
  --   Call                              Version selected
  --   --------------------------------  ---------------------------
  --   student_name(1001)                NUMBER parameter
  --   student_name('Alice','Johnson')   two VARCHAR2 parameters
  --   seats_left(103)                   NUMBER parameter
  --   seats_left('CS202')               VARCHAR2 parameter
  --
  -- Two functions with the same name AND the same parameter types
  -- cannot be distinguished by changing parameter names or return
  -- types alone - Oracle would raise PLS-00307 (too many
  -- declarations match) on any call that fits both.
  -- ---------------------------------------------------------------
  function student_name(p_student_id in number) return varchar2;
  function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2;

  function seats_left(p_course_id in number) return number;
  function seats_left(p_course_code in varchar2) return number;

  function format_rwf(p_amount in number) return varchar2;

end reg_util_pkg;
/

create or replace package body reg_util_pkg is

  -- =============================================
  -- FUNCTION : letter_grade
  -- Purpose  : converts a score to a letter grade (A, B, C, D or F).
  -- Params   : p_score IN NUMBER - the score to convert
  -- Returns  : VARCHAR2 - the letter; NULL for a NULL score
  -- Rules    : R6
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
  -- FUNCTION : round_score
  -- Purpose  : rounds a score to the nearest 0.5 step.
  -- Params   : p_score IN NUMBER - the raw score
  -- Returns  : NUMBER - the rounded score (87.3 -> 87.5)
  -- Rules    : R5
  -- =============================================
  function round_score(p_score in number) return number is
  begin
    -- divide by the step, round to a whole number, multiply back: 87.3 -> 87.5
    return round(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
  end round_score;


  -- =============================================
  -- FUNCTION : student_name (version 1 - by ID)
  -- Purpose  : returns the student's first and last name.
  -- Params   : p_student_id IN NUMBER - the student's ID
  -- Returns  : VARCHAR2 - the full name, or 'Unknown student' if the ID doesn't exist
  -- Rules    : none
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
  -- FUNCTION : student_name (version 2 - from two parts)
  -- Purpose  : builds a name from two parts, trimmed and in proper case.
  -- Params   : p_first_name IN VARCHAR2 - first name
  --            p_last_name  IN VARCHAR2 - last name
  -- Returns  : VARCHAR2 - e.g. '  alice ', 'JOHNSON' -> 'Alice Johnson'
  -- Rules    : none
  -- =============================================
  function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2 is
  begin
    return initcap(trim(p_first_name)) || ' ' || initcap(trim(p_last_name));
  end student_name;


  -- =============================================
  -- FUNCTION : seats_left (version 1 - by ID)
  -- Purpose  : seats still free in a course.
  -- Params   : p_course_id IN NUMBER - the course ID
  -- Returns  : NUMBER - max_students minus Active enrollments;
  --            NULL if the course doesn't exist
  -- Rules    : R3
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
  -- FUNCTION : seats_left (version 2 - by course code)
  -- Purpose  : same result as version 1, looked up by course code;
  --            delegates to version 1.
  -- Params   : p_course_code IN VARCHAR2 - the course code
  -- Returns  : NUMBER - seats left; NULL if the code doesn't exist
  -- Rules    : R3
  -- =============================================
  function seats_left(p_course_code in varchar2) return number is
    v_course_id courses.course_id%type;
  begin
    select course_id
    into v_course_id
    from courses
    where course_code = p_course_code;

    -- v_course_id is a NUMBER, so this resolves to version 1
    return seats_left(v_course_id);
  exception
    when no_data_found then
      return null;
  end seats_left;


  -- =============================================
  -- FUNCTION : format_rwf
  -- Purpose  : formats an amount as text for reports.
  -- Params   : p_amount IN NUMBER - the amount in RWF
  -- Returns  : VARCHAR2 - e.g. 'RWF 1,500,000'; NULL for a NULL amount
  -- Rules    : R10 (display of tuition)
  -- =============================================
  function format_rwf(p_amount in number) return varchar2 is
  begin
    if p_amount is null then
      return null;
    end if;

    -- The third argument pins the separators so output is identical on every setup.
    return 'RWF ' || to_char(p_amount, 'FM999,999,999,990',
                             'NLS_NUMERIC_CHARACTERS=''.,''');
  end format_rwf;

end reg_util_pkg;
/
