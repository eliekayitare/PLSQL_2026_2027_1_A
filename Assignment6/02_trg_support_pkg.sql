-- ============================================================================
-- SCRIPT  : 02_trg_support_pkg.sql
-- Purpose : Phase 1 - Support package for trigger error codes, uniform error
--           raising, and maintenance mode state (Rules R1-R11)
-- Author  : Kelly Tuyisenge | ID: 28417
-- ============================================================================
set serveroutput on size unlimited
set linesize 220

-- ----------------------------------------------------------------------------
-- Package Specification
-- ----------------------------------------------------------------------------
create or replace package trg_support_pkg is
    -- Error-code constants
    c_err_invalid_student    constant pls_integer := -20101;
    c_err_student_not_active constant pls_integer := -20102;
    c_err_course_full        constant pls_integer := -20103;
    c_err_invalid_score      constant pls_integer := -20104;
    c_err_grade_change       constant pls_integer := -20105;
    c_err_course_in_use      constant pls_integer := -20106;
    c_err_capacity_too_low   constant pls_integer := -20107;
    c_err_maintenance_mode   constant pls_integer := -20108;
    c_err_gpa_too_low        constant pls_integer := -20109;

    -- Uniform error raising procedure
    procedure raise_error(p_code   in pls_integer,
                          p_detail in varchar2 default null);

    -- Maintenance mode controls (Rule R10)
    procedure set_maintenance_mode(p_on in boolean);
    function  is_maintenance_mode return boolean;
end trg_support_pkg;
/

-- ----------------------------------------------------------------------------
-- Package Body
-- ----------------------------------------------------------------------------
create or replace package body trg_support_pkg is
    g_maintenance_mode boolean := false;

    function get_standard_message(p_code in pls_integer) return varchar2 is
    begin
        case p_code
            when c_err_invalid_student    then return 'Invalid student data';
            when c_err_student_not_active then return 'Student is not active';
            when c_err_course_full        then return 'Course is full';
            when c_err_invalid_score      then return 'Invalid score';
            when c_err_grade_change       then return 'Direct grade change not allowed';
            when c_err_course_in_use      then return 'Course has existing enrollments';
            when c_err_capacity_too_low   then return 'Capacity below active enrollments';
            when c_err_maintenance_mode   then return 'System is in maintenance mode';
            when c_err_gpa_too_low        then return 'GPA too low for 500-level course';
            else                               return 'Registrar business rule violation';
        end case;
    end get_standard_message;

    procedure raise_error(p_code   in pls_integer,
                          p_detail in varchar2 default null)
    is
        v_msg varchar2(2000);
    begin
        v_msg := get_standard_message(p_code);
        if p_detail is not null then
            v_msg := v_msg || ': ' || p_detail;
        end if;
        raise_application_error(p_code, v_msg);
    end raise_error;

    procedure set_maintenance_mode(p_on in boolean) is
    begin
        g_maintenance_mode := nvl(p_on, false);
    end set_maintenance_mode;

    function is_maintenance_mode return boolean is
    begin
        return g_maintenance_mode;
    end is_maintenance_mode;
end trg_support_pkg;
/

-- ----------------------------------------------------------------------------
-- Verify package status
-- ----------------------------------------------------------------------------
select object_name, object_type, status
from user_objects
where object_name = 'TRG_SUPPORT_PKG'
order by object_type;

-- ----------------------------------------------------------------------------
-- Phase 1 Verification Block:
-- Test raise_error with two error codes + verify Assignment 5 reg_util_pkg
-- ----------------------------------------------------------------------------
begin
    -- Test 1: c_err_course_full (-20103)
    begin
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );
    exception
        when others then
            dbms_output.put_line('Test 1 | SQLCODE = ' || sqlcode
                || ' (matches ' || trg_support_pkg.c_err_course_full || ') | '
                || sqlerrm);
    end;

    -- Test 2: c_err_gpa_too_low (-20109)
    begin
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student 1016 GPA 2.40 is below 3.00 required for CS501'
        );
    exception
        when others then
            dbms_output.put_line('Test 2 | SQLCODE = ' || sqlcode
                || ' (matches ' || trg_support_pkg.c_err_gpa_too_low || ') | '
                || sqlerrm);
    end;

    -- Test 3: Verify maintenance mode toggle
    trg_support_pkg.set_maintenance_mode(true);
    dbms_output.put_line('Maintenance ON  = ' || case when trg_support_pkg.is_maintenance_mode then 'TRUE' else 'FALSE' end);
    trg_support_pkg.set_maintenance_mode(false);
    dbms_output.put_line('Maintenance OFF = ' || case when trg_support_pkg.is_maintenance_mode then 'TRUE' else 'FALSE' end);

    -- Test 4: Verify Assignment 5 reg_util_pkg helpers
    dbms_output.put_line('round_score(87.3) = ' || reg_util_pkg.round_score(87.3)
        || ' | letter_grade(87.5) = ' || reg_util_pkg.letter_grade(87.5));
end;
/
