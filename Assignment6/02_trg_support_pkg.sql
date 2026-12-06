-- ===========================================
-- PACKAGE : trg_support_pkg
-- Phase   : 1 - error codes and maintenance mode
-- Purpose : shared logic for the triggers - one place for the error codes,
--           the standard error messages and the maintenance-mode flag
-- Public  : c_err_invalid_student (-20101), c_err_student_not_active (-20102),
--           c_err_course_full (-20103), c_err_invalid_score (-20104),
--           c_err_grade_change (-20105), c_err_course_in_use (-20106),
--           c_err_capacity_too_low (-20107), c_err_maintenance_mode (-20108),
--           c_err_gpa_too_low (-20109),
--           raise_error, set_maintenance_mode, is_maintenance_mode
-- Rules   : R1 - R11 (error reporting), R10 (maintenance mode)
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
SET SERVEROUTPUT ON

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

  procedure raise_error(p_code in pls_integer, p_detail in varchar2 default null);

  procedure set_maintenance_mode(p_on in boolean);

  function is_maintenance_mode return boolean;

end trg_support_pkg;
/

create or replace package body trg_support_pkg is

  -- Private flag: can only be changed through set_maintenance_mode.
  g_on boolean := false;

  -- =============================================
  -- FUNCTION : message_for (private)
  -- Purpose  : standard message text for each error code.
  -- Params   : p_code IN PLS_INTEGER - one of the c_err_* constants
  -- Returns  : VARCHAR2 - the text, or 'Unknown error' for any other code
  -- Rules    : R1 - R11
  -- =============================================
  function message_for(p_code pls_integer) return varchar2 is
  begin
    return case p_code
             when c_err_invalid_student    then 'Invalid student'
             when c_err_student_not_active then 'Student not active'
             when c_err_course_full        then 'Course is full'
             when c_err_invalid_score      then 'Invalid score'
             when c_err_grade_change       then 'Grade cannot be changed alone'
             when c_err_course_in_use      then 'Course in use'
             when c_err_capacity_too_low   then 'Capacity too low'
             when c_err_maintenance_mode   then 'Maintenance mode'
             when c_err_gpa_too_low        then 'GPA too low'
             else 'Unknown error'
           end;
  end message_for;


  -- =============================================
  -- PROCEDURE : raise_error
  -- Purpose   : raises the application error for a code, with the standard
  --             message followed by an optional detail.
  -- Params    : p_code   IN PLS_INTEGER - error code constant
  --             p_detail IN VARCHAR2    - extra text, e.g. the course code
  -- Rules     : R1 - R11
  -- =============================================
  procedure raise_error(p_code in pls_integer, p_detail in varchar2 default null) is
  begin
    raise_application_error(p_code,
      message_for(p_code) || case when p_detail is not null then ': ' || p_detail end);
  end raise_error;


  -- =============================================
  -- PROCEDURE : set_maintenance_mode
  -- Purpose   : switches maintenance mode on or off.
  -- Params    : p_on IN BOOLEAN - TRUE = on, FALSE = off
  -- Rules     : R10
  -- =============================================
  procedure set_maintenance_mode(p_on in boolean) is
  begin
    g_on := p_on;
  end set_maintenance_mode;


  -- =============================================
  -- FUNCTION : is_maintenance_mode
  -- Purpose  : tells whether maintenance mode is on.
  -- Params   : none
  -- Returns  : BOOLEAN - TRUE when on
  -- Rules    : R10
  -- =============================================
  function is_maintenance_mode return boolean is
  begin
    return g_on;
  end is_maintenance_mode;

end trg_support_pkg;
/
show errors

-- Phase 1 test: two different codes, SQLCODE must equal the constant passed.
begin
  begin
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student);
  exception
    when others then
      dbms_output.put_line(case when sqlcode = trg_support_pkg.c_err_invalid_student
                                then 'PASS ' else 'FAIL ' end || sqlcode || ' ' || sqlerrm);
  end;

  begin
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
  exception
    when others then
      dbms_output.put_line(case when sqlcode = trg_support_pkg.c_err_course_full
                                then 'PASS ' else 'FAIL ' end || sqlcode || ' ' || sqlerrm);
  end;
end;
/

-- The Assignment 5 helpers must still return the right values (B and 87.5).
select reg_util_pkg.letter_grade(87.5) as grade,
       reg_util_pkg.round_score(87.3)  as rounded
from dual;
