-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared logic of the triggers: error codes, one standard way to
--           raise an error, maintenance mode (R10) and small validation helpers.
-- Public  : c_err_* error-code constants, c_enrollment_dropped,
--           raise_error, set_maintenance_mode, is_maintenance_mode,
--           is_valid_email, is_valid_status, course_level
-- Private : g_maintenance (the flag), message_text, c_valid_* status names
-- Rules   : R1, R3 to R5, R6, R9, R10, R11
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
set serveroutput on size unlimited

create or replace package trg_support_pkg is

  -- one constant for each error of the rules table
  c_err_invalid_student     constant pls_integer := -20101;   -- R1
  c_err_student_not_active  constant pls_integer := -20102;   -- R3
  c_err_course_full         constant pls_integer := -20103;   -- R4
  c_err_invalid_score       constant pls_integer := -20104;   -- R5
  c_err_grade_change        constant pls_integer := -20105;   -- R6
  c_err_course_in_use       constant pls_integer := -20106;   -- R9
  c_err_capacity_too_low    constant pls_integer := -20107;   -- R9
  c_err_maintenance_mode    constant pls_integer := -20108;   -- R10
  c_err_gpa_too_low         constant pls_integer := -20109;   -- R11

  -- status an enrollment gets when its student stops being Active (R8)
  c_enrollment_dropped      constant varchar2(10) := 'Dropped';

  procedure raise_error (p_code   in pls_integer,
                         p_detail in varchar2 default null);

  procedure set_maintenance_mode (p_on in boolean);

  function is_maintenance_mode return boolean;

  function is_valid_email  (p_email  in varchar2) return boolean;
  function is_valid_status (p_status in varchar2) return boolean;
  function course_level    (p_course_code in varchar2) return number;

end trg_support_pkg;
/

create or replace package body trg_support_pkg is

  -- R10: the flag is private, so it can only be changed by set_maintenance_mode
  g_maintenance boolean := false;

  -- valid student statuses (R1). 'Active' comes from reg_constants_pkg.
  c_status_inactive  constant varchar2(10) := 'Inactive';
  c_status_suspended constant varchar2(10) := 'Suspended';
  c_status_graduated constant varchar2(10) := 'Graduated';

  -- ---------------------------------------------
  -- PRIVATE FUNCTION message_text
  -- Purpose : the standard text of each error code
  -- ---------------------------------------------
  function message_text (p_code in pls_integer) return varchar2 is
  begin
    return case p_code
             when c_err_invalid_student    then 'Invalid student data'
             when c_err_student_not_active then 'Student is not Active'
             when c_err_course_full        then 'Course is full'
             when c_err_invalid_score      then 'Invalid score'
             when c_err_grade_change       then 'Grade cannot be changed directly, change the score'
             when c_err_course_in_use      then 'Course is in use'
             when c_err_capacity_too_low   then 'Capacity is too low'
             when c_err_maintenance_mode   then 'Maintenance mode is on'
             when c_err_gpa_too_low        then 'GPA is too low for a 500-level course'
             else 'Unknown error'
           end;
  end message_text;

  -- ---------------------------------------------
  -- PROCEDURE raise_error
  -- Purpose : the only place that calls RAISE_APPLICATION_ERROR for the triggers.
  --           Message = standard text, then ': ' and the detail when there is one.
  -- Params  : p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL
  -- ---------------------------------------------
  procedure raise_error (p_code   in pls_integer,
                         p_detail in varchar2 default null) is
  begin
    raise_application_error(p_code,
      substr(message_text(p_code) ||
             case when p_detail is not null then ': ' || p_detail end,
             1, 2000));
  end raise_error;

  procedure set_maintenance_mode (p_on in boolean) is
  begin
    g_maintenance := nvl(p_on, false);
  end set_maintenance_mode;

  function is_maintenance_mode return boolean is
  begin
    return g_maintenance;
  end is_maintenance_mode;

  -- ---------------------------------------------
  -- FUNCTION is_valid_email
  -- Purpose : TRUE when the text has an '@' that is not the first character
  --           and a '.' somewhere after the '@' (not right behind it)
  -- Rules   : R1
  -- ---------------------------------------------
  function is_valid_email (p_email in varchar2) return boolean is
    v_at pls_integer;
  begin
    if p_email is null then
      return false;
    end if;
    v_at := instr(p_email, '@');
    if v_at > 1 and instr(p_email, '.', v_at + 1) > v_at + 1 then
      return true;
    end if;
    return false;
  end is_valid_email;

  -- ---------------------------------------------
  -- FUNCTION is_valid_status
  -- Purpose : TRUE for Active, Inactive, Suspended or Graduated
  -- Rules   : R1
  -- ---------------------------------------------
  function is_valid_status (p_status in varchar2) return boolean is
  begin
    if p_status in (reg_constants_pkg.c_student_active, c_status_inactive,
                    c_status_suspended, c_status_graduated) then
      return true;
    end if;
    return false;                       -- also for NULL
  end is_valid_status;

  -- ---------------------------------------------
  -- FUNCTION course_level
  -- Purpose : first digit of the number in the course code (CS501 -> 5)
  -- Rules   : R11
  -- ---------------------------------------------
  function course_level (p_course_code in varchar2) return number is
  begin
    return to_number(substr(regexp_substr(p_course_code, '[0-9]+'), 1, 1));
  end course_level;

end trg_support_pkg;
/

show errors

-- ===== Phase 1 test: run before any trigger exists =====
-- Two different codes, each in its own inner block; SQLCODE must equal the constant.
declare
  v_text varchar2(40);
begin
  begin
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 25 of 25 seats taken');
  exception
    when others then
      dbms_output.put_line('Test 1 | SQLCODE = ' || sqlcode || ' | ' || sqlerrm);
      dbms_output.put_line('Test 1 | ' ||
        case when sqlcode = trg_support_pkg.c_err_course_full then 'PASS' else 'FAIL' end);
  end;

  begin
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score);
  exception
    when others then
      dbms_output.put_line('Test 2 | SQLCODE = ' || sqlcode || ' | ' || sqlerrm);
      dbms_output.put_line('Test 2 | ' ||
        case when sqlcode = trg_support_pkg.c_err_invalid_score then 'PASS' else 'FAIL' end);
  end;

  -- maintenance flag: starts FALSE, changes only through the procedure
  v_text := case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end;
  dbms_output.put_line('Test 3 | maintenance at start : ' || v_text);
  trg_support_pkg.set_maintenance_mode(true);
  v_text := case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end;
  dbms_output.put_line('Test 3 | after set(TRUE)       : ' || v_text);
  trg_support_pkg.set_maintenance_mode(false);
  v_text := case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end;
  dbms_output.put_line('Test 3 | after set(FALSE)      : ' || v_text);

  -- the Assignment 5 helpers still work
  dbms_output.put_line('Test 4 | letter_grade(90)   = ' || reg_util_pkg.letter_grade(90));
  dbms_output.put_line('Test 4 | letter_grade(89.5) = ' || reg_util_pkg.letter_grade(89.5));
  dbms_output.put_line('Test 4 | letter_grade(59.5) = ' || reg_util_pkg.letter_grade(59.5));
  dbms_output.put_line('Test 4 | round_score(87.3)  = ' || reg_util_pkg.round_score(87.3));
  dbms_output.put_line('Test 4 | round_score(72.2)  = ' || reg_util_pkg.round_score(72.2));

  -- the validation helpers
  dbms_output.put_line('Test 5 | is_valid_email(''jane.doe@email.com'') = ' ||
    case when trg_support_pkg.is_valid_email('jane.doe@email.com') then 'TRUE' else 'FALSE' end);
  dbms_output.put_line('Test 5 | is_valid_email(''jane.doe-at-email'') = ' ||
    case when trg_support_pkg.is_valid_email('jane.doe-at-email') then 'TRUE' else 'FALSE' end);
  dbms_output.put_line('Test 5 | is_valid_status(''Expelled'') = ' ||
    case when trg_support_pkg.is_valid_status('Expelled') then 'TRUE' else 'FALSE' end);
  dbms_output.put_line('Test 5 | course_level(''CS501'') = ' || trg_support_pkg.course_level('CS501'));
end;
/
