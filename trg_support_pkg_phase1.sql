-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : error codes, standard error messages and
--           maintenance mode shared by all triggers (R1-R11)
-- Public  : c_err_invalid_student, c_err_student_not_active,
--           c_err_course_full, c_err_invalid_score,
--           c_err_grade_change, c_err_course_in_use,
--           c_err_capacity_too_low, c_err_maintenance_mode,
--           c_err_gpa_too_low, raise_error,
--           set_maintenance_mode, is_maintenance_mode
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================
create or replace package trg_support_pkg
is
    c_err_invalid_student    constant pls_integer := -20101;
    c_err_student_not_active constant pls_integer := -20102;
    c_err_course_full        constant pls_integer := -20103;
    c_err_invalid_score      constant pls_integer := -20104;
    c_err_grade_change       constant pls_integer := -20105;
    c_err_course_in_use      constant pls_integer := -20106;
    c_err_capacity_too_low   constant pls_integer := -20107;
    c_err_maintenance_mode   constant pls_integer := -20108;
    c_err_gpa_too_low        constant pls_integer := -20109;

    procedure raise_error(p_code   in pls_integer,
                          p_detail in varchar2 default null);

    procedure set_maintenance_mode(p_on in boolean);

    function is_maintenance_mode return boolean;
end trg_support_pkg;
/

create or replace package body trg_support_pkg
is
    g_maintenance_mode boolean := false;

    function error_text(p_code in pls_integer) return varchar2
    is
    begin
        return case p_code
                   when c_err_invalid_student    then 'Invalid student data'
                   when c_err_student_not_active then 'Student is not active'
                   when c_err_course_full        then 'Course is full'
                   when c_err_invalid_score      then 'Invalid score'
                   when c_err_grade_change       then 'Grade cannot be changed without the score'
                   when c_err_course_in_use      then 'Course is still in use'
                   when c_err_capacity_too_low   then 'Capacity too low'
                   when c_err_maintenance_mode   then 'Enrollments are in maintenance mode'
                   when c_err_gpa_too_low        then 'GPA too low for a 500-level course'
                   else 'Unknown registrar error'
               end;
    end error_text;


    procedure raise_error(p_code   in pls_integer,
                          p_detail in varchar2 default null)
    is
        v_message varchar2(2000);
    begin
        v_message := error_text(p_code);

        if p_detail is not null then
            v_message := v_message || ': ' || p_detail;
        end if;

        raise_application_error(p_code, v_message);
    end raise_error;

   
    procedure set_maintenance_mode(p_on in boolean)
    is
    begin
        g_maintenance_mode := nvl(p_on, false);
    end set_maintenance_mode;

   
    function is_maintenance_mode return boolean
    is
    begin
        return g_maintenance_mode;
    end is_maintenance_mode;
end trg_support_pkg;
/

set serveroutput on


select object_name, object_type, status
from user_objects
where object_name = 'TRG_SUPPORT_PKG'
order by object_type;

begin
    begin
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    exception
        when others then
            dbms_output.put_line('SQLCODE : ' || sqlcode);
            dbms_output.put_line('SQLERRM : ' || sqlerrm);
            if sqlcode = trg_support_pkg.c_err_course_full then
                dbms_output.put_line('Test 1  : PASS (sqlcode equals c_err_course_full)');
            else
                dbms_output.put_line('Test 1  : FAIL');
            end if;
    end;

    dbms_output.put_line('');

    begin
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'student 1016 has GPA 2.7');
    exception
        when others then
            dbms_output.put_line('SQLCODE : ' || sqlcode);
            dbms_output.put_line('SQLERRM : ' || sqlerrm);
            if sqlcode = trg_support_pkg.c_err_gpa_too_low then
                dbms_output.put_line('Test 2  : PASS (sqlcode equals c_err_gpa_too_low)');
            else
                dbms_output.put_line('Test 2  : FAIL');
            end if;
    end;

    dbms_output.put_line('');

    if trg_support_pkg.is_maintenance_mode then
        dbms_output.put_line('Maintenance at start : TRUE');
    else
        dbms_output.put_line('Maintenance at start : FALSE');
    end if;

    trg_support_pkg.set_maintenance_mode(true);

    if trg_support_pkg.is_maintenance_mode then
        dbms_output.put_line('After setting on     : TRUE');
    else
        dbms_output.put_line('After setting on     : FALSE');
    end if;

    trg_support_pkg.set_maintenance_mode(false);

    if trg_support_pkg.is_maintenance_mode then
        dbms_output.put_line('After setting off    : TRUE');
    else
        dbms_output.put_line('After setting off    : FALSE');
    end if;
end;
/

select reg_util_pkg.round_score(87.3) as round_87_3,
       reg_util_pkg.round_score(91.2) as round_91_2,
       reg_util_pkg.letter_grade(90) as grade_90,
       reg_util_pkg.letter_grade(89.5) as grade_89_5,
       reg_util_pkg.letter_grade(59.5) as grade_59_5,
       reg_util_pkg.letter_grade(null) as grade_null
from dual;
