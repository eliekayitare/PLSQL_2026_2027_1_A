-- ===========================================
-- package : trg_support_pkg
-- purpose : trigger error codes and maintenance mode support
-- rules   : r10-r11 trigger support
-- public  : raise_error, set_maintenance_mode, is_maintenance_mode
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

create or replace package trg_support_pkg as
c_err_invalid_student constant pls_integer:=-20101;
c_err_student_not_active constant pls_integer:=-20102;
c_err_course_full constant pls_integer:=-20103;
c_err_invalid_score constant pls_integer:=-20104;
c_err_grade_change constant pls_integer:=-20105;
c_err_course_in_use constant pls_integer:=-20106;
c_err_capacity_too_low constant pls_integer:=-20107;
c_err_maintenance_mode constant pls_integer:=-20108;
c_err_gpa_too_low constant pls_integer:=-20109;
procedure raise_error(p_code in pls_integer,p_detail in varchar2 default null);
procedure set_maintenance_mode(p_on in boolean);
function is_maintenance_mode
return boolean;
end trg_support_pkg;
/
create or replace package body trg_support_pkg as
g_maintenance boolean:=false;
function error_text(p pls_integer)
return varchar2 is
begin
    case p
when c_err_invalid_student then
return 'Invalid student data';
when c_err_student_not_active then
return 'Student is not Active';
when c_err_course_full then
return 'Course is full';
when c_err_invalid_score then
return 'Score must be between 0 and 100';
when c_err_grade_change then
return 'Grade cannot change without score';
when c_err_course_in_use then
return 'Course has enrollments';
when c_err_capacity_too_low then
return 'Capacity below active enrollment count';
when c_err_maintenance_mode then
return 'Maintenance mode is enabled';
when c_err_gpa_too_low then
return 'GPA below 500-level requirement';
else
    return 'Unknown registrar error';
end case;
end;
procedure raise_error(p_code in pls_integer,p_detail in varchar2 default null) is
begin raise_application_error(p_code,error_text(p_code)||case
when p_detail is not null then
': '||p_detail end);
end;
procedure set_maintenance_mode(p_on in boolean) is
begin g_maintenance:=p_on;
end;
function is_maintenance_mode
return boolean is
begin
    return g_maintenance;
end;
end trg_support_pkg;
/
set serveroutput on;
begin
    begin trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,'test');
    exception
when others then
dbms_output.put_line(sqlcode||' '||sqlerrm);
end;
begin trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,'test');
exception
when others then
dbms_output.put_line(sqlcode||' '||sqlerrm);
end;
dbms_output.put_line(reg_util_pkg.letter_grade(87.3)||' '||reg_util_pkg.round_score(87.3));
end;
/
