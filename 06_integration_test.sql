-- ===========================================
-- script  : 06_integration_test.sql
-- phase   : 5.1 - integration test (single transaction, rolled back)
-- author  : [Alliance] | id: [28756]
-- ===========================================
-- run the whole script in ONE session (f5 in sql developer):
-- the session counters of registrar_pkg live in the session.
--
-- c_topup_fixture:
--   false = run exactly as the assignment describes (default).
--   true  = only if your seed data is incomplete: adds up to 3 filler
--           enrollments to course 115 inside the same transaction so that
--           test p5 (course full) can happen. they are rolled back with
--           everything else. if you turn this on, say so in your readme.

set serveroutput on size unlimited
set linesize 220

declare
  c_topup_fixture   constant boolean := false;

  v_msg             varchar2(300);
  v_old             number;
  v_new             number;
  v_enr_before      pls_integer;
  v_enr_after       pls_integer;
  v_log_before      pls_integer;
  v_log_after       pls_integer;
  v_status_before   students.status%type;
  v_status_after    students.status%type;
  v_max_before      courses.max_students%type;
  v_max_after       courses.max_students%type;
  v_p1_enr          number;
  v_p9_enr          number;
  v_score_before    number;
  v_score_after     number;
  v_seats_id        number;
  v_seats_code      number;

  procedure show(p_test in varchar2, p_expected in varchar2, p_actual in varchar2) is
  begin
    dbms_output.put_line(rpad(p_test, 5) || 'expected: ' || rpad(p_expected, 50)
                         || ' actual: ' || p_actual);
  end show;
begin
  -- ---------- snapshot before anything changes ----------
  select count(*) into v_enr_before from enrollments;
  select count(*) into v_log_before from registrar_log;
  select status        into v_status_before from students where student_id = 1049;
  select max_students  into v_max_before    from courses  where course_id  = 115;
  dbms_output.put_line('before: enrollments = ' || v_enr_before
                       || ', registrar_log rows = ' || v_log_before);

  registrar_pkg.reset_session;   -- start the test with all counters at zero

  -- ---------- prepare the test conditions ----------
  update students set status = 'Suspended' where student_id = 1049;
  update courses  set max_students = 3     where course_id  = 115;

  if c_topup_fixture then
    insert into enrollments (enrollment_id, student_id, course_id, status)
    select enrollment_seq.nextval, student_id, 115, reg_constants_pkg.c_enroll_active
      from (select student_id
              from students
             where student_id not in (1020, 1049)
               and status = reg_constants_pkg.c_student_active
               and student_id not in (select student_id from enrollments
                                       where course_id = 115)
             order by student_id
             fetch first 3 rows only);
  end if;

  dbms_output.put_line('--------------- tests ---------------');

  -- p1 .. p6: enrollments
  registrar_pkg.enroll_student(1010, 103, v_msg);
  show('P1', 'Enrolled', v_msg);

  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  show('P2', 'Rejected: ALREADY ENROLLED', v_msg);

  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  show('P3', 'Rejected: GPA TOO LOW', v_msg);

  registrar_pkg.enroll_student(1049, 104, v_msg);
  show('P4', 'Rejected: STUDENT NOT ACTIVE', v_msg);

  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  show('P5', 'Rejected: COURSE FULL', v_msg);

  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  show('P6', 'Rejected: COURSE NOT FOUND', v_msg);

  -- p7: seats left, both versions
  v_seats_id   := reg_util_pkg.seats_left(103);
  v_seats_code := reg_util_pkg.seats_left('CS202');
  show('P7', 'both return 14', v_seats_id || ' and ' || v_seats_code);

  -- p8: score on the enrollment created in p1 (found with sql, not typed)
  begin
    select enrollment_id
      into v_p1_enr
      from enrollments
     where student_id = 1010
       and course_id  = 103;
  exception
    when no_data_found then
      v_p1_enr := null;
  end;
  registrar_pkg.record_score(v_p1_enr, 87.3, v_msg);
  show('P8', 'Score saved: 87.5 (B)', v_msg);

  -- p9: out-of-range score on an existing graded enrollment, score must not change
  select min(enrollment_id)
    into v_p9_enr
    from enrollments
   where score is not null
     and enrollment_id <> nvl(v_p1_enr, -1);
  select max(score) into v_score_before from enrollments where enrollment_id = v_p9_enr;
  registrar_pkg.record_score(v_p9_enr, 105, v_msg);
  select max(score) into v_score_after from enrollments where enrollment_id = v_p9_enr;
  show('P9', 'Rejected, score unchanged', v_msg || ' | enrollment ' || v_p9_enr
       || ' score ' || nvl(to_char(v_score_before), 'null') || ' -> '
       || nvl(to_char(v_score_after), 'null'));

  -- p10: gpa
  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  show('P10', '2.80 -> 3.05', to_char(v_old, 'fm0.00') || ' -> ' || to_char(v_new, 'fm0.00'));

  -- p11: tuition
  show('P11', 'RWF 2,100,000 and RWF 1,500,000',
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) || ' and '
       || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

  -- p12: session summary
  dbms_output.put_line('P12  expected: Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1');
  registrar_pkg.print_session_summary;

  -- ---------- rollback ----------
  rollback;
  dbms_output.put_line('--------------- rollback done ---------------');

  -- readme question 3: summary after rollback, before reset_session
  dbms_output.put_line('summary after rollback (before reset_session):');
  registrar_pkg.print_session_summary;

  -- p13: reset, then summary
  registrar_pkg.reset_session;
  dbms_output.put_line('P13  expected: all counters 0');
  registrar_pkg.print_session_summary;

  -- p15: proof that the database is back as it was
  select count(*) into v_enr_after from enrollments;
  select count(*) into v_log_after  from registrar_log;
  select status       into v_status_after from students where student_id = 1049;
  select max_students into v_max_after    from courses  where course_id  = 115;

  dbms_output.put_line('--------------- p15 proof ---------------');
  dbms_output.put_line('enrollments : before ' || v_enr_before || ', after ' || v_enr_after
                       || case when v_enr_before = v_enr_after then '  -> PASS' else '  -> FAIL' end);
  dbms_output.put_line('registrar_log: before ' || v_log_before || ', after ' || v_log_after
                       || case when v_log_before = v_log_after then '  -> PASS' else '  -> FAIL' end);
  dbms_output.put_line('student 1049 status: ' || v_status_before || ' -> ' || v_status_after
                       || case when v_status_before = v_status_after then '  -> PASS' else '  -> FAIL' end);
  dbms_output.put_line('course 115 max_students: ' || v_max_before || ' -> ' || v_max_after
                       || case when v_max_before = v_max_after then '  -> PASS' else '  -> FAIL' end);
exception
  when others then
    rollback;
    dbms_output.put_line('test aborted and rolled back: ' || sqlerrm);
end;
/

-- p15: the same proof as plain sql (screenshot this)
select count(*) as enrollments_after_rollback from enrollments;
select count(*) as registrar_log_rows          from registrar_log;
select student_id, status        from students where student_id = 1049;
select course_id, max_students   from courses  where course_id  = 115;

-- ===========================================
-- p14: calling a private routine from outside the package
-- step 1: uncomment the block below, run it, take the screenshot of the
--         compilation error (pls-00302), then comment it out again.
-- ===========================================
-- begin
--   dbms_output.put_line(registrar_pkg.can_enroll(1010, 103));
-- end;
-- /

-- step 2 (safe to keep in the script): the same call made through dynamic sql,
-- so the script still finishes without stopping; it prints the oracle error text
begin
  execute immediate
    'begin dbms_output.put_line(registrar_pkg.can_enroll(1010, 103)); end;';
exception
  when others then
    dbms_output.put_line('P14 error: ' || sqlerrm);
end;
/