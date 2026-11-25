-- phase 1: trigger support package body


create or replace package body trg_support_pkg as


    g_maintenance_mode boolean := false;


    function error_message(p_code in pls_integer) return varchar2
    is
    begin
        case p_code
            when c_err_invalid_student then
                return 'Invalid student';
            when c_err_student_not_active then
                return 'Student is not active';
            when c_err_course_full then
                return 'Course is full';
            when c_err_invalid_score then
                return 'Invalid score';
            when c_err_grade_change then
                return 'Grade cannot be changed alone';
            when c_err_course_in_use then
                return 'Course is in use';
            when c_err_capacity_too_low then
                return 'Course capacity is too low';
            when c_err_maintenance_mode then
                return 'Maintenance mode is active';
            when c_err_gpa_too_low then
                return 'GPA is too low';
            else
                return 'Unknown error';
        end case;
    end error_message;


    procedure raise_error(p_code in pls_integer, p_detail in varchar2 default null)
    is
        v_message varchar2(500);
    begin
        v_message := error_message(p_code);

        if p_detail is not null then
            v_message := v_message || ': ' || p_detail;
        end if;

        raise_application_error(p_code, v_message);
    end raise_error;


    procedure set_maintenance_mode(p_on in boolean)
    is
    begin
        g_maintenance_mode := p_on;
    end set_maintenance_mode;


    function is_maintenance_mode return boolean
    is
    begin
        return g_maintenance_mode;
    end is_maintenance_mode;


end trg_support_pkg;


/

