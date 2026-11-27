-- ===========================================
-- package : trg_support_pkg
-- purpose : error codes and one standard error format for all triggers (r1-r11),
--           and the maintenance-mode switch for rule r10
-- public  : c_err_invalid_student, c_err_student_not_active, c_err_course_full,
--           c_err_invalid_score, c_err_grade_change, c_err_course_in_use,
--           c_err_capacity_too_low, c_err_maintenance_mode, c_err_gpa_too_low,
--           raise_error, set_maintenance_mode, is_maintenance_mode
-- private : error_text, g_maintenance
-- author  : Alliance | id: 28756
-- ===========================================

create or replace package trg_support_pkg as

  -- one constant per error of the rules table
  c_err_invalid_student    constant pls_integer := -20101;  -- r1
  c_err_student_not_active constant pls_integer := -20102;  -- r3
  c_err_course_full        constant pls_integer := -20103;  -- r4
  c_err_invalid_score      constant pls_integer := -20104;  -- r5
  c_err_grade_change       constant pls_integer := -20105;  -- r6
  c_err_course_in_use      constant pls_integer := -20106;  -- r9
  c_err_capacity_too_low   constant pls_integer := -20107;  -- r9
  c_err_maintenance_mode   constant pls_integer := -20108;  -- r10
  c_err_gpa_too_low        constant pls_integer := -20109;  -- r11

  procedure raise_error(p_code   in pls_integer,
                        p_detail in varchar2 default null);

  procedure set_maintenance_mode(p_on in boolean);

  function is_maintenance_mode return boolean;

end trg_support_pkg;
/

show errors

create or replace package body trg_support_pkg as

  -- the maintenance flag is private: it can only be changed through
  -- set_maintenance_mode. note: package variables belong to one session.
  g_maintenance boolean := false;

  -- ---------------------------------------------------------
  -- error_text (private)
  -- purpose : the standard text for an error code
  -- params  : p_code (in)
  -- ---------------------------------------------------------
  function error_text(p_code in pls_integer) return varchar2 is
  begin
    return case p_code
             when c_err_invalid_student    then 'Invalid student data'
             when c_err_student_not_active then 'Student is not Active'
             when c_err_course_full        then 'Course is full'
             when c_err_invalid_score      then 'Invalid score'
             when c_err_grade_change       then 'A grade cannot be changed on its own'
             when c_err_course_in_use      then 'Course is in use'
             when c_err_capacity_too_low   then 'Capacity is lower than the current enrollments'
             when c_err_maintenance_mode   then 'Maintenance mode is on'
             when c_err_gpa_too_low        then 'GPA is too low for this course'
             else 'Unknown error'
           end;
  end error_text;

  -- ---------------------------------------------------------
  -- raise_error
  -- purpose : raise an application error with the standard text and a detail
  -- params  : p_code (in) one of the c_err_ constants,
  --           p_detail (in) extra information, may be null
  -- note    : oracle adds the 'ORA-20103: ' prefix itself, so the message
  --           built here starts with the standard text.
  -- ---------------------------------------------------------
  procedure raise_error(p_code   in pls_integer,
                        p_detail in varchar2 default null) is
  begin
    raise_application_error(
      p_code,
      error_text(p_code) || case when p_detail is not null then ': ' || p_detail end);
  end raise_error;

  -- ---------------------------------------------------------
  -- set_maintenance_mode
  -- purpose : switch maintenance mode on or off (rule r10)
  -- params  : p_on (in) true = on
  -- ---------------------------------------------------------
  procedure set_maintenance_mode(p_on in boolean) is
  begin
    g_maintenance := nvl(p_on, false);
  end set_maintenance_mode;

  -- ---------------------------------------------------------
  -- is_maintenance_mode
  -- purpose : true while maintenance mode is on
  -- ---------------------------------------------------------
  function is_maintenance_mode return boolean is
  begin
    return g_maintenance;
  end is_maintenance_mode;

end trg_support_pkg;
/

show errors

-- ===========================================
-- test of the package before any trigger exists
-- ===========================================
set serveroutput on size unlimited
begin
  -- test 1: raise_error with a detail
  begin
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 25 of 25 seats taken');
  exception
    when others then
      dbms_output.put_line('test 1: sqlcode = ' || sqlcode);
      dbms_output.put_line('        sqlerrm = ' || substr(sqlerrm, 1, instr(sqlerrm || chr(10), chr(10)) - 1));
      dbms_output.put_line('        ' || case when sqlcode = trg_support_pkg.c_err_course_full
                                             then 'PASS' else 'FAIL' end);
  end;

  -- test 2: another code, without a detail (uses the default null)
  begin
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score);
  exception
    when others then
      dbms_output.put_line('test 2: sqlcode = ' || sqlcode);
      dbms_output.put_line('        sqlerrm = ' || substr(sqlerrm, 1, instr(sqlerrm || chr(10), chr(10)) - 1));
      dbms_output.put_line('        ' || case when sqlcode = trg_support_pkg.c_err_invalid_score
                                             then 'PASS' else 'FAIL' end);
  end;

  -- test 3: maintenance mode starts off and can only be changed through the procedure
  dbms_output.put_line('maintenance at start : '
    || case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end);
  trg_support_pkg.set_maintenance_mode(true);
  dbms_output.put_line('after set(true)      : '
    || case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end);
  trg_support_pkg.set_maintenance_mode(false);
  dbms_output.put_line('after set(false)     : '
    || case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end);

  -- test 4: the assignment 5 helpers still work
  dbms_output.put_line('letter_grade(95)   = ' || reg_util_pkg.letter_grade(95));
  dbms_output.put_line('letter_grade(89.5) = ' || reg_util_pkg.letter_grade(89.5));
  dbms_output.put_line('letter_grade(59.9) = ' || reg_util_pkg.letter_grade(59.9));
  dbms_output.put_line('letter_grade(null) = ' || nvl(reg_util_pkg.letter_grade(null), '(null)'));
  dbms_output.put_line('round_score(87.3)  = ' || reg_util_pkg.round_score(87.3));
  dbms_output.put_line('round_score(87.8)  = ' || reg_util_pkg.round_score(87.8));
end;
/