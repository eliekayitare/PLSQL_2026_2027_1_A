-- Integration tests P1-P15

SET SERVEROUTPUT ON SIZE UNLIMITED

select
    (select count(*) from students) as total_students,
    (select count(*) from courses) as total_courses,
    (select count(*) from enrollments) as total_enrollments,
    (select count(*) from registrar_log) as total_logs
from dual;

-- Setup test conditions in the active transaction
update students set status = 'Suspended' where student_id = 1049;
update courses  set max_students = 3     where course_id = 115;

DECLARE
    v_msg      varchar2(400);
    v_old_gpa  number;
    v_new_gpa  number;
    v_enr_p1   enrollments.enrollment_id%type;
    v_c103_id  courses.course_id%type;
begin
    registrar_pkg.reset_session;
    select course_id into v_c103_id from courses where course_id = 103;

    -- P1: Enroll student 1010 in course 103
    registrar_pkg.enroll_student(1010, 103, v_msg);
    dbms_output.put_line('P1: ' || v_msg);

    select max(enrollment_id) into v_enr_p1
    from enrollments where student_id = 1010 and course_id = v_c103_id;

    -- P2: Duplicate enrollment
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    dbms_output.put_line('P2: ' || v_msg);

    -- P3: 500-level course with gpa below 3.0
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    dbms_output.put_line('P3: ' || v_msg);

    -- P4: Non-active student
    registrar_pkg.enroll_student(1049, 'CS101', v_msg);
    dbms_output.put_line('P4: ' || v_msg);

    -- P5: Course full (note course_code string in test call)
    registrar_pkg.enroll_student(1010, 'ENG101', v_msg);
    dbms_output.put_line('P5: ' || v_msg);

    -- P6: Unknown course code
    registrar_pkg.enroll_student(1010, 'XX999', v_msg);
    dbms_output.put_line('P6: ' || v_msg);

    -- P7: Overloaded seats_left by id and by code
    dbms_output.put_line('P7: seats_left(103)=' || reg_util_pkg.seats_left(103) || ', seats_left(CS202)=' || reg_util_pkg.seats_left('CS202'));

    -- P8: Score rounding and grade calculation on P1 enrollment
    registrar_pkg.record_score(v_enr_p1, 87.3, v_msg);
    dbms_output.put_line('P8: ' || v_msg);

    -- P9: Out-of-range score rejected
    registrar_pkg.record_score(v_enr_p1, 105, v_msg);
    dbms_output.put_line('P9: ' || v_msg);

    -- P10: gpa recalculation for student 1010
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    dbms_output.put_line('P10: ' || to_char(v_old_gpa, 'FM0.00') || ' -> ' || to_char(v_new_gpa, 'FM0.00'));

    -- P11: Tuition formatted for students 1001 and 1010
    dbms_output.put_line('P11: 1001=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) || ', 1010=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    -- P12: Session summary before reset
    dbms_output.put_line('--- P12 Summary ---');
    registrar_pkg.print_session_summary;

    -- P13: Reset counters and reprint summary
    registrar_pkg.reset_session;
    dbms_output.put_line('--- P13 Summary After Reset ---');
    registrar_pkg.print_session_summary;
end;
/

--P14: Direct call to private function from outside package
DECLARE
    v_elig varchar2(50);
begin
     v_elig := registrar_pkg.can_enroll(1010, 103);
end;
/

-- P15: Rollback all test changes and verify clean database state
rollback;

select
    (select count(*) from students) as total_students,
    (select count(*) from courses) as total_courses,
    (select count(*) from enrollments) as total_enrollments,
    (select count(*) from registrar_log) as total_logs

    
from dual;

-- readme Qnst 3 check: print summary after rollback before calling reset_session

begin

    registrar_pkg.print_session_summary;

end;


/
