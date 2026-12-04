create or replace package trg_support_pkg is
    -- Error-code constants for rules R1-R11
    c_err_invalid_student     constant pls_integer := -20101;
    c_err_student_not_active  constant pls_integer := -20102;
    c_err_course_full         constant pls_integer := -20103;
    c_err_invalid_score       constant pls_integer := -20104;
    c_err_grade_change        constant pls_integer := -20105;
    c_err_course_in_use       constant pls_integer := -20106;
    c_err_capacity_too_low    constant pls_integer := -20107;
    c_err_maintenance_mode    constant pls_integer := -20108;
    c_err_gpa_too_low         constant pls_integer := -20109;

    procedure raise_error(
        p_code   in pls_integer,
        p_detail in varchar2 default null
    );

    procedure set_maintenance_mode(p_on in boolean);
    function is_maintenance_mode return boolean;
end trg_support_pkg;
/

create or replace package body trg_support_pkg is
    g_maintenance_mode boolean := false;

    function error_text(p_code in pls_integer) return varchar2 is
    begin
        case p_code
            when c_err_invalid_student then
                return 'Invalid student data';
            when c_err_student_not_active then
                return 'Student is not active';
            when c_err_course_full then
                return 'Course is full';
            when c_err_invalid_score then
                return 'Score must be between 0 and 100';
            when c_err_grade_change then
                return 'Grade cannot be changed directly without changing score';
            when c_err_course_in_use then
                return 'Course has existing enrollments and cannot be deleted';
            when c_err_capacity_too_low then
                return 'Capacity cannot be set below active enrollments';
            when c_err_maintenance_mode then
                return 'Enrollments are in maintenance mode';
            when c_err_gpa_too_low then
                return 'GPA is below minimum required for 500-level course';
            else
                return 'Registrar rule violation';
        end case;
    end error_text;

    procedure raise_error(
        p_code   in pls_integer,
        p_detail in varchar2 default null
    ) is
        v_msg varchar2(400);
    begin
        v_msg := error_text(p_code);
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

-- Quick test block for Phase 1
set serveroutput on;
begin
    begin
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'Test detail');
    exception
        when others then
            dbms_output.put_line('Test 1 SQLCODE: ' || sqlcode || ' | ' || sqlerrm);
    end;

    begin
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'GPA 2.40 < 3.00');
    exception
        when others then
            dbms_output.put_line('Test 2 SQLCODE: ' || sqlcode || ' | ' || sqlerrm);
    end;

    dbms_output.put_line('round_score(87.3): ' || reg_util_pkg.round_score(87.3));
    dbms_output.put_line('letter_grade(87.5): ' || reg_util_pkg.letter_grade(87.5));
end;
/