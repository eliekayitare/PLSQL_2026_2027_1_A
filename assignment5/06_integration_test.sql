-- author: justine umutoniwase | id: 28782

set serveroutput on size unlimited
set linesize 200
set pagesize 100

variable v_max_log number

begin
    select nvl(max(log_id), 0)
    into :v_max_log
    from REGISTRAR_LOG;
end;
/

select count(*) as enrollments_before from ENROLLMENTS;

update STUDENTS
set status = 'Suspended'
where student_id = 1049;

update COURSES
set max_students = 3
where course_id = 115;

declare
    v_message       varchar2(400);
    v_enrollment_id number;
    v_score         number;
    v_old_gpa       number;
    v_new_gpa       number;
begin
    registrar_pkg.reset_session;

    registrar_pkg.enroll_student(1010, 103, v_message);
    dbms_output.put_line('P1  : ' || v_message);

    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    dbms_output.put_line('P2  : ' || v_message);

    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    dbms_output.put_line('P3  : ' || v_message);

    registrar_pkg.enroll_student(1049, 104, v_message);
    dbms_output.put_line('P4  : ' || v_message);

    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    dbms_output.put_line('P5  : ' || v_message);

    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    dbms_output.put_line('P6  : ' || v_message);

    dbms_output.put_line('P7  : seats_left(103) = ' || reg_util_pkg.seats_left(103)
                         || ', seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

    select enrollment_id
    into v_enrollment_id
    from ENROLLMENTS
    where student_id = 1010
    and course_id = 103;

    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    dbms_output.put_line('P8  : enrollment ' || v_enrollment_id || ' -> ' || v_message);

    registrar_pkg.record_score(5, 105, v_message);

    select score
    into v_score
    from ENROLLMENTS
    where enrollment_id = 5;

    dbms_output.put_line('P9  : ' || v_message || ' (score still ' || v_score || ')');

    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    dbms_output.put_line('P10 : ' || to_char(v_old_gpa, 'fm0.00') || ' -> ' || to_char(v_new_gpa, 'fm0.00'));

    dbms_output.put_line('P11 : 1001 = ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
                         || ', 1010 = ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    dbms_output.put_line('P12 :');
    registrar_pkg.print_session_summary;
end;
/

select action, count(*) as rows_logged
from REGISTRAR_LOG
where log_id > :v_max_log
group by action
order by action;

-- P14: remove the "--" once, run it, take the screenshot (PLS-00302), then put the "--" back
-- declare
--     v_result varchar2(30);
-- begin
--     v_result := registrar_pkg.can_enroll(1010, 103);
-- end;
-- /

rollback;

begin
    dbms_output.put_line('After ROLLBACK, before reset_session:');
    registrar_pkg.print_session_summary;

    registrar_pkg.reset_session;
    dbms_output.put_line('P13 : after reset_session');
    registrar_pkg.print_session_summary;
end;
/

select count(*) as enrollments_after from ENROLLMENTS;

select count(*) as test_rows_in_log
from REGISTRAR_LOG
where log_id > :v_max_log;

select student_id, status
from STUDENTS
where student_id = 1049;

select course_id, max_students
from COURSES
where course_id = 115;
