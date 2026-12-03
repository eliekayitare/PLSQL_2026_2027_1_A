-- ============================================================
-- Assignment 6 | Phase 1: trg_support_pkg
-- Author: Rugema Bill Gates | ID: 28293
-- Error codes, message text and maintenance mode (R10) live here so the
-- triggers stay short and every error looks the same.
-- ============================================================
set serveroutput on;

create or replace package trg_support_pkg as

  -- One constant per rule in the project brief
  c_err_invalid_student     constant pls_integer := -20101;
  c_err_student_not_active  constant pls_integer := -20102;
  c_err_course_full         constant pls_integer := -20103;
  c_err_invalid_score       constant pls_integer := -20104;
  c_err_grade_change        constant pls_integer := -20105;
  c_err_course_in_use       constant pls_integer := -20106;
  c_err_capacity_too_low    constant pls_integer := -20107;
  c_err_maintenance_mode    constant pls_integer := -20108;
  c_err_gpa_too_low         constant pls_integer := -20109;

  procedure raise_error(p_code   in pls_integer,
                        p_detail in varchar2 default null);

  procedure set_maintenance_mode(p_on in boolean);
  function  is_maintenance_mode return boolean;

end trg_support_pkg;
/

create or replace package body trg_support_pkg as

  -- private flag — only this package body can change it
  g_maintenance_mode boolean := false;

  -- private: standard message for each code
  function message_for(p_code pls_integer) return varchar2 is
  begin
    return case p_code
      when c_err_invalid_student     then 'Invalid student data'
      when c_err_student_not_active  then 'Student is not active'
      when c_err_course_full         then 'Course is full'
      when c_err_invalid_score       then 'Invalid score'
      when c_err_grade_change        then 'Grade cannot be changed on its own'
      when c_err_course_in_use       then 'Course still has enrollments'
      when c_err_capacity_too_low    then 'Capacity is lower than active enrollments'
      when c_err_maintenance_mode    then 'Maintenance mode is active'
      when c_err_gpa_too_low         then 'GPA too low for 500-level course'
      else                                'Unknown trigger error'
    end;
  end message_for;

  procedure raise_error(p_code   in pls_integer,
                        p_detail in varchar2 default null) is
    v_msg varchar2(4000) := message_for(p_code);
  begin
    if p_detail is not null then
      v_msg := v_msg || ': ' || p_detail;
    end if;
    raise_application_error(p_code, v_msg);
  end raise_error;

  procedure set_maintenance_mode(p_on in boolean) is
  begin
    g_maintenance_mode := p_on;
  end set_maintenance_mode;

  function is_maintenance_mode return boolean is
  begin
    return g_maintenance_mode;
  end is_maintenance_mode;

end trg_support_pkg;
/

-- ---- Test block (Phase 1) ------------------------------------
declare
  v_code pls_integer;
begin
  begin
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
      'CS202 has 25 of 25 seats taken');
  exception when others then
    v_code := sqlcode;
    dbms_output.put_line('Test 1: SQLCODE=' || sqlcode);
    dbms_output.put_line('Test 1: SQLERRM=' || sqlerrm);
    if v_code = trg_support_pkg.c_err_course_full then
      dbms_output.put_line('Test 1 PASS');
    else
      dbms_output.put_line('Test 1 FAIL');
    end if;
  end;

  begin
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
      'CS501 needs GPA 3.0');
  exception when others then
    v_code := sqlcode;
    dbms_output.put_line('Test 2: SQLCODE=' || sqlcode);
    dbms_output.put_line('Test 2: SQLERRM=' || sqlerrm);
    if v_code = trg_support_pkg.c_err_gpa_too_low then
      dbms_output.put_line('Test 2 PASS');
    else
      dbms_output.put_line('Test 2 FAIL');
    end if;
  end;

  -- maintenance flag round-trip
  trg_support_pkg.set_maintenance_mode(true);
  dbms_output.put_line('Maintenance ON  -> ' ||
    case when trg_support_pkg.is_maintenance_mode then 'TRUE' else 'FALSE' end);
  trg_support_pkg.set_maintenance_mode(false);
  dbms_output.put_line('Maintenance OFF -> ' ||
    case when trg_support_pkg.is_maintenance_mode then 'TRUE' else 'FALSE' end);

  -- prove reg_util_pkg from Assignment 5 still does its job
  dbms_output.put_line('letter_grade(87.3) = ' || reg_util_pkg.letter_grade(87.3));
  dbms_output.put_line('round_score(87.3)  = ' || reg_util_pkg.round_score(87.3));
end;
/