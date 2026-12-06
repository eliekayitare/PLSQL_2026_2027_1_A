set serveroutput on size unlimited

-- PACKAGE : trg_support_pkg
-- Purpose : error codes and messages for the triggers, and the maintenance switch
-- Public  : c_err_ constants, status and action constants, raise_error,
--           set_maintenance_mode, is_maintenance_mode
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
create or replace package trg_support_pkg is

  c_err_invalid_student    constant pls_integer := -20101;
  c_err_student_not_active constant pls_integer := -20102;
  c_err_course_full        constant pls_integer := -20103;
  c_err_invalid_score      constant pls_integer := -20104;
  c_err_grade_change       constant pls_integer := -20105;
  c_err_course_in_use      constant pls_integer := -20106;
  c_err_capacity_too_low   constant pls_integer := -20107;
  c_err_maintenance_mode   constant pls_integer := -20108;
  c_err_gpa_too_low        constant pls_integer := -20109;

  -- student statuses allowed by R1 (Active comes from reg_constants_pkg)
  c_status_inactive        constant varchar2(20) := 'Inactive';
  c_status_suspended       constant varchar2(20) := 'Suspended';
  c_status_graduated       constant varchar2(20) := 'Graduated';

  -- enrollment status set by R8
  c_enroll_dropped         constant varchar2(20) := 'Dropped';

  -- ENROLLMENT_AUDIT.action values (R7)
  c_action_insert          constant char(1) := 'I';
  c_action_update          constant char(1) := 'U';
  c_action_delete          constant char(1) := 'D';

  procedure raise_error (p_code   in pls_integer,
                         p_detail in varchar2 default null);

  procedure set_maintenance_mode (p_on in boolean);

  function is_maintenance_mode return boolean;

end trg_support_pkg;
/

create or replace package body trg_support_pkg is

  -- private: only set_maintenance_mode can change it
  g_maintenance_mode boolean := false;

  -- Purpose: the standard text for an error code (private)
  -- Params : p_code
  function error_text (p_code in pls_integer) return varchar2 is
  begin
    return case p_code
             when c_err_invalid_student    then 'Invalid student data'
             when c_err_student_not_active then 'Student is not active'
             when c_err_course_full        then 'Course is full'
             when c_err_invalid_score      then 'Invalid score'
             when c_err_grade_change       then 'Grade can only change through the score'
             when c_err_course_in_use      then 'Course is still in use'
             when c_err_capacity_too_low   then 'Capacity is too low'
             when c_err_maintenance_mode   then 'Enrollments are locked for maintenance'
             when c_err_gpa_too_low        then 'GPA is too low for this course'
             else 'Unknown registrar error'
           end;
  end error_text;

  -- Purpose: raises the error with its standard text, followed by the detail
  -- Params : p_code, p_detail
  procedure raise_error (p_code   in pls_integer,
                         p_detail in varchar2 default null) is
  begin
    raise_application_error(p_code,
                            error_text(p_code)
                            || case when p_detail is not null then ': ' || p_detail end);
  end raise_error;

  -- Purpose: turns maintenance mode on or off (R10)
  -- Params : p_on
  procedure set_maintenance_mode (p_on in boolean) is
  begin
    g_maintenance_mode := nvl(p_on, false);
  end set_maintenance_mode;

  -- Purpose: tells whether maintenance mode is on (R10)
  -- Params : none
  function is_maintenance_mode return boolean is
  begin
    return g_maintenance_mode;
  end is_maintenance_mode;

end trg_support_pkg;
/

show errors package body trg_support_pkg

select object_name, object_type, status
  from user_objects
 where object_name = 'TRG_SUPPORT_PKG'
 order by object_type;

-- test block, run before any trigger exists
begin
  -- test 1: course full
  begin
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 25 of 25 seats taken');
    dbms_output.put_line('FAIL: no error was raised');
  exception
    when others then
      dbms_output.put_line('SQLCODE = ' || sqlcode || ' | ' || sqlerrm);
      if sqlcode = trg_support_pkg.c_err_course_full then
        dbms_output.put_line('PASS: SQLCODE matches c_err_course_full');
      else
        dbms_output.put_line('FAIL: expected ' || trg_support_pkg.c_err_course_full);
      end if;
  end;

  -- test 2: GPA too low, no detail
  begin
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low);
    dbms_output.put_line('FAIL: no error was raised');
  exception
    when others then
      dbms_output.put_line('SQLCODE = ' || sqlcode || ' | ' || sqlerrm);
      if sqlcode = trg_support_pkg.c_err_gpa_too_low then
        dbms_output.put_line('PASS: SQLCODE matches c_err_gpa_too_low');
      else
        dbms_output.put_line('FAIL: expected ' || trg_support_pkg.c_err_gpa_too_low);
      end if;
  end;

  -- maintenance switch
  dbms_output.put_line('Maintenance at start : '
                       || case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end);
  trg_support_pkg.set_maintenance_mode(true);
  dbms_output.put_line('After set to TRUE    : '
                       || case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end);
  trg_support_pkg.set_maintenance_mode(false);
  dbms_output.put_line('After set to FALSE   : '
                       || case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end);
end;
/

-- the Assignment 5 helpers the triggers reuse still give the right values
select s.score,
       reg_util_pkg.round_score(s.score)                            as rounded,
       reg_util_pkg.letter_grade(reg_util_pkg.round_score(s.score)) as grade
  from (select 100  as score from dual union all
        select 89.8        from dual union all
        select 87.3        from dual union all
        select 79.74       from dual union all
        select 60          from dual union all
        select 59.7        from dual union all
        select 0           from dual union all
        select null        from dual) s;
