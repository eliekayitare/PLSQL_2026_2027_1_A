-- INSY 8311 - Assignment 5: Registrar Module 2.0
-- Phase 5: Integration test (P1 to P15)
-- Author: Rugema Bill Gates | ID: 28293
-- the data changes are done in ONE transaction that ends with rollback,
-- so the script can be run again and again with the same result

set serveroutput on;

declare
  v_start_log_id  registrar_log.log_id%type;
  v_message       varchar2(200);
  v_enrollment_id enrollments.enrollment_id%type;
  v_old_gpa       number;
  v_new_gpa       number;
  v_seats_by_id   number;
  v_seats_by_code number;
begin
  -- last log id before the test, so only this run is counted at the end
  select nvl(max(log_id), 0) into v_start_log_id
  from registrar_log;

  -- test conditions
  dbms_output.put_line('--- test conditions ---');
  update students set status = 'Suspended' where student_id = 1049;
  update courses set max_students = 3 where course_id = 115;
  dbms_output.put_line('Student 1049 suspended, course 115 limited to 3 seats');

  -- P1 to P6: enrollments (the first call also runs the initialization section)
  dbms_output.put_line('--- enrollments ---');

  registrar_pkg.enroll_student(1010, 103, v_message);
  dbms_output.put_line('P1: ' || v_message);

  registrar_pkg.enroll_student(1001, 'CS101', v_message);
  dbms_output.put_line('P2: ' || v_message);

  registrar_pkg.enroll_student(1016, 'CS501', v_message);
  dbms_output.put_line('P3: ' || v_message);

  registrar_pkg.enroll_student(1049, 104, v_message);
  dbms_output.put_line('P4: ' || v_message);

  registrar_pkg.enroll_student(1020, 'ENG101', v_message);
  dbms_output.put_line('P5: ' || v_message);

  registrar_pkg.enroll_student(1030, 'XX999', v_message);
  dbms_output.put_line('P6: ' || v_message);

  -- P7: seats left, by id and by code (the code version calls the id version)
  dbms_output.put_line('--- seats left ---');
  v_seats_by_id := reg_util_pkg.seats_left(103);
  v_seats_by_code := reg_util_pkg.seats_left('CS202');
  dbms_output.put_line('P7: seats_left(103) = ' || v_seats_by_id ||
                       ', seats_left(''CS202'') = ' || v_seats_by_code);

  -- P8 and P9: scores
  dbms_output.put_line('--- scores ---');

  -- enrollment created in P1, found with SQL
  select enrollment_id into v_enrollment_id
  from enrollments
  where student_id = 1010 and course_id = 103;

  registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
  dbms_output.put_line('P8: ' || v_message);

  registrar_pkg.record_score(5, 105, v_message);
  dbms_output.put_line('P9: ' || v_message);

  -- P10: gpa
  dbms_output.put_line('--- gpa ---');
  registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  dbms_output.put_line('P10: student 1010: ' || v_old_gpa || ' -> ' || v_new_gpa);

  -- P11: tuition
  dbms_output.put_line('--- tuition ---');
  dbms_output.put_line('P11: student 1001 = ' ||
                       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) ||
                       ', student 1010 = ' ||
                       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

  -- reports (phase 4 outputs)
  dbms_output.put_line('--- reports ---');
  report_pkg.student_transcript(1010);
  report_pkg.course_report('Computer Science');

  -- P12: session summary
  dbms_output.put_line('--- P12: session summary ---');
  registrar_pkg.print_session_summary;

  -- log rows of this run
  dbms_output.put_line('--- log rows per action for this run ---');
  for lg in (select action, count(*) as total
             from registrar_log
             where log_id > v_start_log_id
             group by action
             order by action) loop
    dbms_output.put_line(lg.action || ': ' || lg.total);
  end loop;

  -- end of the transaction
  rollback;
  dbms_output.put_line('--- rolled back ---');
end;
/


-- README question 3: summary again AFTER the rollback and BEFORE reset_session
begin
  dbms_output.put_line('--- summary after ROLLBACK, before reset_session ---');
  registrar_pkg.print_session_summary;
end;
/


-- P13: reset_session, then the summary again
begin
  registrar_pkg.reset_session;
  dbms_output.put_line('--- P13: summary after reset_session ---');
  registrar_pkg.print_session_summary;
end;
/


-- P14: can_enroll is private, so calling it from outside must not compile.
-- 1) remove the comment marks below and run the block, take the screenshot
--    (expected: PLS-00302: component 'CAN_ENROLL' must be declared)
-- 2) put the comment marks back
/*
begin
  dbms_output.put_line(registrar_pkg.can_enroll(1010, 103));
end;
/
*/


-- P15: after the rollback the data is back to how it was
select count(*) as enrollment_rows from enrollments;

select count(*) as log_rows from registrar_log;

select status as student_1049_status from students where student_id = 1049;

select max_students as course_115_max_students from courses where course_id = 115;
