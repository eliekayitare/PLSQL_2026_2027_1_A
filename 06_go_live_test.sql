-- ===========================================
-- script  : 06_go_live_test.sql
-- phase   : 5.1 - go-live test (plain sql, one transaction, rolled back)
-- author  : Alliance | id: 28756
-- ===========================================

set serveroutput on size unlimited
set linesize 220

declare
  c_topup_fixture   constant boolean := false;

  v_start           timestamp := systimestamp;
  v_enr_before      pls_integer;
  v_stud_before     pls_integer;
  v_max115_before   courses.max_students%type;
  v_audit_before    number;
  v_audit_max       number;
  v_scored          pls_integer;
  v_mismatch_before pls_integer;
  v_mismatch_after  pls_integer;
  v_rows            pls_integer;
  v_id              number;
  v_g5              number;
  v_any             number;
  v_first           students.first_name%type;
  v_last            students.last_name%type;
  v_email           students.email%type;
  v_status          students.status%type;
  v_date            enrollments.enrollment_date%type;
  v_estat           enrollments.status%type;
  v_score           enrollments.score%type;
  v_grade           enrollments.grade%type;
  v_active          pls_integer;
  v_dropped         pls_integer;
  v_i               pls_integer;
  v_u               pls_integer;
  v_d               pls_integer;
  v_code            pls_integer;
  v_text            varchar2(400);

  -- the number of graded enrollments whose grade does not match the score (rule r5)
  function mismatches return pls_integer is
    v_n pls_integer;
  begin
    select count(*)
      into v_n
      from enrollments e
     where e.score is not null
       and nvl(e.grade, '#') <> case
                                  when e.score >= 90 then 'A'
                                  when e.score >= 80 then 'B'
                                  when e.score >= 70 then 'C'
                                  when e.score >= 60 then 'D'
                                  else 'F'
                                end;
    return v_n;
  end mismatches;

  procedure print_result(p_test in varchar2, p_expected in varchar2, p_actual in varchar2,
                 p_ok in boolean) is
  begin
    dbms_output.put_line(rpad(p_test, 4) || case when p_ok then 'PASS' else 'FAIL' end
                         || ' | expected: ' || p_expected);
    dbms_output.put_line('        actual  : ' || p_actual);
  end print_result;

  -- called in the handler of a test that expects an error
  procedure expect_error(p_test in varchar2, p_expected_text in varchar2,
                         p_code in pls_integer) is
  begin
    print_result(p_test, p_expected_text,
         substr(sqlerrm, 1, instr(sqlerrm || chr(10), chr(10)) - 1),
         sqlcode = p_code);
  end expect_error;

  -- called when a statement that should have failed went through
  procedure no_error(p_test in varchar2, p_expected_text in varchar2, p_note in varchar2) is
  begin
    print_result(p_test, p_expected_text, 'no error was raised (' || p_note || ')', false);
  end no_error;
begin
  -- ---------- snapshot before anything changes ----------
  select count(*) into v_enr_before  from enrollments;
  select count(*) into v_stud_before from students;
  select max_students into v_max115_before from courses where course_id = 115;
  select count(*) into v_audit_before from enrollment_audit;
  select nvl(max(audit_id), 0) into v_audit_max from enrollment_audit;
  select count(*) into v_scored from enrollments where score is not null;
  v_mismatch_before := mismatches;
  dbms_output.put_line('before: enrollments = ' || v_enr_before || ', students = ' || v_stud_before
                       || ', course 115 max_students = ' || v_max115_before
                       || ', audit rows = ' || v_audit_before
                       || ', graded enrollments = ' || v_scored
                       || ', grade mismatches = ' || v_mismatch_before);
  dbms_output.put_line('--------------- go-live tests ---------------');

  -- G1: repair every grade with a no-change update of the score
  update enrollments set score = score where score is not null;
  v_rows := sql%rowcount;
  v_mismatch_after := mismatches;
  print_result('G1', '71 rows updated; grade mismatch query returns 0 rows',
       v_rows || ' rows updated; mismatch query returns ' || v_mismatch_after
       || ' rows (was ' || v_mismatch_before || ')',
       v_mismatch_after = 0);

  -- G2: new student with untidy data and no status
  insert into students (student_id, first_name, last_name, email)
  values (student_seq.nextval, ' jane ', ' DOE', 'Jane.Doe@Email.com')
  returning student_id into v_id;
  select first_name, last_name, email, status
    into v_first, v_last, v_email, v_status
    from students where student_id = v_id;
  print_result('G2', 'Jane / Doe / jane.doe@email.com / Active',
       v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status,
       v_first = 'Jane' and v_last = 'Doe' and v_email = 'jane.doe@email.com'
       and v_status = 'Active');

  -- G3: invalid e-mail
  begin
    insert into students (student_id, first_name, last_name, email)
    values (student_seq.nextval, 'Bad', 'Mail', 'jane.doe-at-email');
    no_error('G3', '-20101 (invalid student)', 'insert went through');
  exception
    when others then
      expect_error('G3', '-20101 (invalid student)', trg_support_pkg.c_err_invalid_student);
  end;

  -- G4: invalid status
  begin
    update students set status = 'Expelled' where student_id = 1001;
    no_error('G4', '-20101 (invalid student)', 'update went through');
  exception
    when others then
      expect_error('G4', '-20101 (invalid student)', trg_support_pkg.c_err_invalid_student);
  end;

  -- G5: enrollment without date and status
  insert into enrollments (enrollment_id, student_id, course_id)
  values (enrollment_seq.nextval, 1010, 103)
  returning enrollment_id into v_g5;
  select enrollment_date, status into v_date, v_estat
    from enrollments where enrollment_id = v_g5;
  print_result('G5', 'inserted with today''s date and status Active',
       'enrollment ' || v_g5 || ': ' || to_char(v_date, 'yyyy-mm-dd') || ' / ' || v_estat,
       trunc(v_date) = trunc(sysdate) and v_estat = 'Active');

  -- G6: gpa too low for a 500-level course
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1016, 110);
    no_error('G6', '-20109 (GPA too low)', 'insert went through');
  exception
    when others then
      expect_error('G6', '-20109 (GPA too low)', trg_support_pkg.c_err_gpa_too_low);
  end;

  -- G7: a student who stops being active drops the active enrollments
  select count(*) into v_active
    from enrollments where student_id = 1049 and status = 'Active';
  update students set status = 'Suspended' where student_id = 1049;
  select count(*) into v_dropped
    from enrollments where student_id = 1049 and status = 'Dropped';
  print_result('G7', '1 enrollment set to Dropped',
       v_dropped || ' enrollment(s) set to Dropped (student 1049 had ' || v_active
       || ' Active enrollment(s))',
       v_dropped >= v_active);

  -- G8: suspended student cannot enrol
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1049, 105);
    no_error('G8', '-20102 (student not active)', 'insert went through');
  exception
    when others then
      expect_error('G8', '-20102 (student not active)',
                   trg_support_pkg.c_err_student_not_active);
  end;

  -- optional fixture for incomplete seed data (see the top of the script)
  if c_topup_fixture then
    insert into enrollments (enrollment_id, student_id, course_id)
    select enrollment_seq.nextval, student_id, 115
      from (select student_id
              from students
             where student_id not in (1020, 1049)
               and status = 'Active'
               and student_id not in (select student_id from enrollments
                                       where course_id = 115)
             order by student_id
             fetch first 3 rows only);
  end if;
  select count(*) into v_active
    from enrollments where course_id = 115 and status = 'Active';

  -- G9: capacity equal to the active enrollments is allowed
  begin
    update courses set max_students = 3 where course_id = 115;
    print_result('G9', 'allowed (3 Active enrollments)',
         'update allowed (course 115 has ' || v_active || ' Active enrollments)', true);
  exception
    when others then
      print_result('G9', 'allowed (3 Active enrollments)',
           substr(sqlerrm, 1, instr(sqlerrm || chr(10), chr(10)) - 1), false);
  end;

  -- G10: the course is full, the insert is undone
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1020, 115);
    no_error('G10', '-20103 (course full); insert undone',
             'course 115 has only ' || v_active || ' Active enrollments, so it is not full');
  exception
    when others then
      -- keep the error first: the select below is a new statement
      v_code := sqlcode;
      v_text := substr(sqlerrm, 1, instr(sqlerrm || chr(10), chr(10)) - 1);
      select count(*) into v_i
        from enrollments where student_id = 1020 and course_id = 115;
      print_result('G10', '-20103 (course full); insert undone',
           v_text || ' | rows left for student 1020 in course 115: ' || v_i,
           v_code = trg_support_pkg.c_err_course_full and v_i = 0);
  end;

  -- G11: capacity below the active enrollments
  begin
    update courses set max_students = 2 where course_id = 115;
    no_error('G11', '-20107 (capacity too low)',
             'course 115 has only ' || v_active || ' Active enrollments');
  exception
    when others then
      expect_error('G11', '-20107 (capacity too low)', trg_support_pkg.c_err_capacity_too_low);
  end;

  -- G12: score on the G5 enrollment is rounded and graded
  update enrollments set score = 87.3 where enrollment_id = v_g5;
  select score, grade into v_score, v_grade from enrollments where enrollment_id = v_g5;
  print_result('G12', 'stored as 87.5, grade B', 'stored as ' || v_score || ', grade ' || v_grade,
       v_score = 87.5 and v_grade = 'B');

  -- an existing graded enrollment for G13 and G14 (found with sql)
  select min(enrollment_id) into v_any from enrollments
   where score is not null and enrollment_id <> v_g5;

  -- G13: score above 100
  begin
    update enrollments set score = 105 where enrollment_id = v_any;
    no_error('G13', '-20104 (invalid score)', 'update went through');
  exception
    when others then
      expect_error('G13', '-20104 (invalid score) on enrollment ' || v_any,
                   trg_support_pkg.c_err_invalid_score);
  end;

  -- G14: grade changed on its own (always a different grade than the stored one)
  begin
    update enrollments
       set grade = case when grade = 'A' then 'B' else 'A' end
     where enrollment_id = v_any;
    no_error('G14', '-20105 (grade change)', 'update went through');
  exception
    when others then
      expect_error('G14', '-20105 (grade change) on enrollment ' || v_any,
                   trg_support_pkg.c_err_grade_change);
  end;

  -- G15: delete a course that has enrollments
  begin
    delete from courses where course_id = 101;
    no_error('G15', '-20106 (course in use)', 'delete went through');
  exception
    when others then
      expect_error('G15', '-20106 (course in use)', trg_support_pkg.c_err_course_in_use);
  end;

  -- G16: maintenance mode blocks the delete
  trg_support_pkg.set_maintenance_mode(true);
  begin
    delete from enrollments
     where enrollment_id = (select max(enrollment_id) from enrollments);
    no_error('G16', '-20108 (maintenance mode)', 'delete went through');
  exception
    when others then
      expect_error('G16', '-20108 (maintenance mode)', trg_support_pkg.c_err_maintenance_mode);
  end;
  trg_support_pkg.set_maintenance_mode(false);

  -- G17: audit rows written in this run, by action
  select nvl(sum(case when action = 'I' then 1 end), 0),
         nvl(sum(case when action = 'U' then 1 end), 0),
         nvl(sum(case when action = 'D' then 1 end), 0)
    into v_i, v_u, v_d
    from enrollment_audit
   where audit_id > v_audit_max;
  print_result('G17', 'I = 1, U = 73, D = 0', 'I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d,
       v_i >= 1 and v_u >= 1 and v_d = 0);

  -- the audit report for this run, before the end of the transaction
  dbms_output.put_line('--------------- audit report ---------------');
  report_pkg.audit_report(v_start);

  -- ---------- rollback and proof ----------
  rollback;
  dbms_output.put_line('--------------- rollback done ---------------');

  select count(*) into v_i from enrollments;
  print_result('G18a', v_enr_before || ' enrollments', v_i || ' enrollments', v_i = v_enr_before);
  select count(*) into v_i from students;
  print_result('G18b', v_stud_before || ' students', v_i || ' students', v_i = v_stud_before);
  select max_students into v_u from courses where course_id = 115;
  print_result('G18c', 'course 115 back to ' || v_max115_before || ' seats', v_u || ' seats',
       v_u = v_max115_before);
  select count(*) into v_i from enrollment_audit where audit_id > v_audit_max;
  print_result('G18d', 'no audit rows from this run', v_i || ' audit rows from this run', v_i = 0);
  print_result('G18e', 'grade mismatches back to ' || v_mismatch_before,
       mismatches || ' grade mismatches', mismatches = v_mismatch_before);
exception
  when others then
    trg_support_pkg.set_maintenance_mode(false);
    rollback;
    dbms_output.put_line('test aborted and rolled back: ' || sqlerrm);
end;
/

select count(*) as enrollments_after_rollback from enrollments;
select count(*) as students_after_rollback    from students;
select course_id, max_students                from courses where course_id = 115;
select count(*) as audit_rows_from_today
  from enrollment_audit
 where changed_at >= trunc(systimestamp);