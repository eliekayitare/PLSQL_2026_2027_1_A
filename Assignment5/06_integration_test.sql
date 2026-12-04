set serveroutput on;

update students set status = 'Suspended' where student_id = 1049;
update courses set max_students = 3 where course_id = 115;

declare
    v_msg      varchar2(200);
    v_old_gpa  number;
    v_new_gpa  number;
    v_enr_p1   enrollments.enrollment_id%type;
begin
    registrar_pkg.enroll_student(1010, 103, v_msg);
    dbms_output.put_line('P1: ' || v_msg);

    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    dbms_output.put_line('P2: ' || v_msg);

    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    dbms_output.put_line('P3: ' || v_msg);

    registrar_pkg.enroll_student(1049, 104, v_msg);
    dbms_output.put_line('P4: ' || v_msg);

    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    dbms_output.put_line('P5: ' || v_msg);

    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    dbms_output.put_line('P6: ' || v_msg);

    dbms_output.put_line(
        'P7: seats_left(103)=' || reg_util_pkg.seats_left(103) ||
        ', seats_left(''CS202'')=' || reg_util_pkg.seats_left('CS202')
    );

    select enrollment_id
    into v_enr_p1
    from enrollments
    where student_id = 1010 and course_id = 103;

    registrar_pkg.record_score(v_enr_p1, 87.3, v_msg);
    dbms_output.put_line('P8: ' || v_msg);

    registrar_pkg.record_score(5, 105, v_msg);
    dbms_output.put_line('P9: ' || v_msg);

    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    dbms_output.put_line('P10: ' || to_char(v_old_gpa, '0.00') || ' -> ' || to_char(v_new_gpa, '0.00'));

    dbms_output.put_line(
        'P11: 1001=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) ||
        ', 1010=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010))
    );

    dbms_output.put_line('--- P12: Session Summary ---');
    registrar_pkg.print_session_summary;

    dbms_output.put_line('--- P13: After Reset ---');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
end;
/

-- declare
--     v_res varchar2(50);
-- begin
--     v_res := registrar_pkg.can_enroll(1010, 103);
-- end;
-- /

rollback;

select count(*) as enrollments_count from enrollments;
select count(*) as test_log_count from registrar_log;

begin
    registrar_pkg.print_session_summary;
end;
/