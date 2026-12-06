-- =====================================================================
-- 06_integration_test.sql  (Phase 5.1)
-- Purpose : runs tests P1 to P15 against the four packages in ONE
--           transaction, prints the session summary, then rolls
--           everything back and proves the data is unchanged.
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- Run as  : a script (F5 in SQL Developer, or @ in SQL*Plus) with
--           autocommit OFF.
-- Order   : P1-P12, ROLLBACK, P15 checks, summary again (README Q3),
--           then P13 (reset). P14 is commented out at the end of the
--           test block: uncomment it once to take the screenshot.
-- =====================================================================
set serveroutput on size unlimited

-- ---------------------------------------------------------------------
-- Snapshot before the test (bind variables survive the ROLLBACK)
-- ---------------------------------------------------------------------
variable g_enr_before number
variable g_log_before number

begin
  select count(*)              into :g_enr_before from enrollments;
  select nvl(max(log_id), 0)   into :g_log_before from registrar_log;
end;
/

print g_enr_before
print g_log_before

-- ---------------------------------------------------------------------
-- Prepare the conditions
-- ---------------------------------------------------------------------
update students set status       = 'Suspended' where student_id = 1049;
update courses  set max_students = 3           where course_id  = 115;

-- ---------------------------------------------------------------------
-- P1 to P12
-- ---------------------------------------------------------------------
declare
  v_msg        varchar2(200);
  v_p1_enr     enrollments.enrollment_id%type;
  v_seats_id   number;
  v_seats_code number;
  v_before     enrollments.score%type;
  v_after      enrollments.score%type;
  v_old        number;
  v_new        number;
begin
  registrar_pkg.reset_session;   -- start the counters from zero

  -- enrollments
  registrar_pkg.enroll_student(1010, 103, v_msg);
  dbms_output.put_line('P1  | ' || v_msg);

  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  dbms_output.put_line('P2  | ' || v_msg);

  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  dbms_output.put_line('P3  | ' || v_msg);

  registrar_pkg.enroll_student(1049, 104, v_msg);
  dbms_output.put_line('P4  | ' || v_msg);

  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  dbms_output.put_line('P5  | ' || v_msg);

  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  dbms_output.put_line('P6  | ' || v_msg);

  -- both overloads of seats_left
  v_seats_id   := reg_util_pkg.seats_left(103);
  v_seats_code := reg_util_pkg.seats_left('CS202');
  dbms_output.put_line('P7  | seats_left(103) = ' || v_seats_id
                       || ', seats_left(''CS202'') = ' || v_seats_code);

  -- P1's enrollment ID, found with SQL (not typed by hand)
  select enrollment_id
    into v_p1_enr
    from enrollments
   where student_id = 1010
     and course_id  = 103;

  registrar_pkg.record_score(v_p1_enr, 87.3, v_msg);
  dbms_output.put_line('P8  | enrollment ' || v_p1_enr || ': ' || v_msg);

  -- out-of-range score: the stored score must not change
  select score into v_before from enrollments where enrollment_id = 5;
  registrar_pkg.record_score(5, 105, v_msg);
  select score into v_after  from enrollments where enrollment_id = 5;
  dbms_output.put_line('P9  | ' || v_msg || ' | score before: '
                       || nvl(to_char(v_before), 'NULL') || ', after: '
                       || nvl(to_char(v_after), 'NULL'));

  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  dbms_output.put_line('P10 | 1010: ' || to_char(v_old, 'fm0.00')
                       || ' -> ' || to_char(v_new, 'fm0.00'));

  dbms_output.put_line('P11 | 1001: '
                       || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
                       || ' | 1010: '
                       || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

  dbms_output.put_line('P12 |');
  registrar_pkg.print_session_summary;
end;
/

-- P7 again, this time from plain SQL
select reg_util_pkg.seats_left(103)     as seats_by_id,
       reg_util_pkg.seats_left('CS202') as seats_by_code
  from dual;

-- P11 again from plain SQL
select student_id,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(student_id)) as tuition
  from students
 where student_id in (1001, 1010)
 order by student_id;

-- the log rows the test wrote (these must disappear after ROLLBACK)
select log_id, action, student_id, course_id, details
  from registrar_log
 where log_id > :g_log_before
 order by log_id;

-- ---------------------------------------------------------------------
-- P14: a private routine cannot be called from outside the package.
-- Uncomment, run once, screenshot the PLS-00302 error, comment again.
-- ---------------------------------------------------------------------
-- declare
--   v_result varchar2(30);
-- begin
--   v_result := registrar_pkg.can_enroll(1010, 103);
-- end;
-- /

-- ---------------------------------------------------------------------
-- Undo the whole test
-- ---------------------------------------------------------------------
rollback;

-- ---------------------------------------------------------------------
-- P15: prove the data is back
-- ---------------------------------------------------------------------
select count(*)        as enrollments_now,
       :g_enr_before   as enrollments_before
  from enrollments;

select count(*) as test_rows_left_in_log
  from registrar_log
 where log_id > :g_log_before;

select student_id, status       from students where student_id = 1049;
select course_id,  max_students from courses  where course_id  = 115;

-- ---------------------------------------------------------------------
-- README Q3: summary again after the ROLLBACK, before reset_session
-- ---------------------------------------------------------------------
exec registrar_pkg.print_session_summary

-- ---------------------------------------------------------------------
-- P13: reset, then summary (all counters 0)
-- ---------------------------------------------------------------------
exec registrar_pkg.reset_session
exec registrar_pkg.print_session_summary
