set serveroutput on size unlimited

-- Go-Live test: G1 to G17 run as plain SQL in one transaction,
-- then ROLLBACK, then G18 proves the data is back to how it was.

variable b_enrollments number
variable b_students    number
variable b_max_115     number
variable b_audit       number

begin
  trg_support_pkg.set_maintenance_mode(false);

  select count(*)     into :b_enrollments from enrollments;
  select count(*)     into :b_students    from students;
  select max_students into :b_max_115     from courses where course_id = 115;
  select count(*)     into :b_audit       from enrollment_audit;
end;
/

print b_enrollments
print b_students
print b_max_115
print b_audit

declare
  v_start      timestamp := systimestamp;
  v_rows       pls_integer;
  v_count      pls_integer;
  v_scored     pls_integer;
  v_g1_rows    pls_integer := 0;
  v_g7_dropped pls_integer := 0;
  v_g5_id      enrollments.enrollment_id%type;
  v_student_id students.student_id%type;
  v_first      students.first_name%type;
  v_last       students.last_name%type;
  v_email      students.email%type;
  v_status     students.status%type;
  v_date       enrollments.enrollment_date%type;
  v_score      enrollments.score%type;
  v_grade      enrollments.grade%type;
  v_ins        pls_integer;
  v_upd        pls_integer;
  v_del        pls_integer;
begin
  -- G1: every graded score goes through the score trigger again
  begin
    select count(*) into v_scored from enrollments where score is not null;

    update enrollments
       set score = score
     where score is not null;
    v_g1_rows := sql%rowcount;

    select count(*)
      into v_count
      from enrollments
     where score is not null
       and (grade is null
            or grade <> case
                          when score >= 90 then 'A'
                          when score >= 80 then 'B'
                          when score >= 70 then 'C'
                          when score >= 60 then 'D'
                          else 'F'
                        end);

    dbms_output.put_line('G1 ' || v_g1_rows || ' rows updated, grade mismatches now: ' || v_count);
    if v_g1_rows = v_scored and v_count = 0 then
      dbms_output.put_line('G1 PASS');
    else
      dbms_output.put_line('G1 FAIL');
    end if;
  exception
    when others then
      dbms_output.put_line('G1 FAIL: ' || sqlerrm);
  end;

  -- G2: names and email are cleaned, status defaults to Active
  begin
    select max(student_id) + 1 into v_student_id from students;

    insert into students (student_id, first_name, last_name, email)
    values (v_student_id, ' jane ', ' DOE', 'Jane.Doe@Email.com');

    select first_name, last_name, email, status
      into v_first, v_last, v_email, v_status
      from students
     where student_id = v_student_id;

    dbms_output.put_line('G2 stored as ' || v_first || ' / ' || v_last
                         || ' / ' || v_email || ' / ' || v_status);
    if v_first = 'Jane' and v_last = 'Doe'
       and v_email = 'jane.doe@email.com' and v_status = 'Active' then
      dbms_output.put_line('G2 PASS');
    else
      dbms_output.put_line('G2 FAIL');
    end if;
  exception
    when others then
      dbms_output.put_line('G2 FAIL: ' || sqlerrm);
  end;

  -- G3: email without '@'
  begin
    insert into students (student_id, first_name, last_name, email)
    select max(student_id) + 1, 'Jane', 'Doe', 'jane.doe-atemail'
      from students;
    dbms_output.put_line('G3 FAIL: no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_invalid_student then
        dbms_output.put_line('G3 PASS: ' || sqlerrm);
      else
        dbms_output.put_line('G3 FAIL: ' || sqlerrm);
      end if;
  end;

  -- G4: status that does not exist
  begin
    update students
       set status = 'Expelled'
     where student_id = 1001;
    dbms_output.put_line('G4 FAIL: no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_invalid_student then
        dbms_output.put_line('G4 PASS: ' || sqlerrm);
      else
        dbms_output.put_line('G4 FAIL: ' || sqlerrm);
      end if;
  end;

  -- G5: no date or status given (NULL is passed on purpose, so the
  -- trigger fills them, not the column defaults)
  begin
    insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    values (enrollment_seq.nextval, 1010, 103, null, null);

    select enrollment_id, enrollment_date, status
      into v_g5_id, v_date, v_status
      from enrollments
     where student_id = 1010
       and course_id  = 103;

    dbms_output.put_line('G5 enrollment ' || v_g5_id || ' on '
                         || to_char(v_date, 'YYYY-MM-DD') || ' / ' || v_status);
    if trunc(v_date) = trunc(sysdate) and v_status = 'Active' then
      dbms_output.put_line('G5 PASS');
    else
      dbms_output.put_line('G5 FAIL');
    end if;
  exception
    when others then
      dbms_output.put_line('G5 FAIL: ' || sqlerrm);
  end;

  -- G6: 500-level course, GPA below 3.0
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1016, 110);
    dbms_output.put_line('G6 FAIL: no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_gpa_too_low then
        dbms_output.put_line('G6 PASS: ' || sqlerrm);
      else
        dbms_output.put_line('G6 FAIL: ' || sqlerrm);
      end if;
  end;

  -- G7: suspending a student drops their Active enrollments
  begin
    select count(*)
      into v_count
      from enrollments
     where student_id = 1049
       and status     = 'Active';

    update students
       set status = 'Suspended'
     where student_id = 1049;

    select count(*)
      into v_rows
      from enrollments
     where student_id = 1049
       and status     = 'Active';

    v_g7_dropped := v_count - v_rows;
    dbms_output.put_line('G7 ' || v_g7_dropped || ' enrollment(s) set to Dropped');
    if v_rows = 0 and v_g7_dropped > 0 then
      dbms_output.put_line('G7 PASS');
    else
      dbms_output.put_line('G7 FAIL');
    end if;
  exception
    when others then
      dbms_output.put_line('G7 FAIL: ' || sqlerrm);
  end;

  -- G8: the suspended student cannot enroll
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1049, 105);
    dbms_output.put_line('G8 FAIL: no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_student_not_active then
        dbms_output.put_line('G8 PASS: ' || sqlerrm);
      else
        dbms_output.put_line('G8 FAIL: ' || sqlerrm);
      end if;
  end;

  -- G9: capacity set to exactly the Active enrollments
  begin
    update courses
       set max_students = 3
     where course_id = 115;
    v_rows := sql%rowcount;

    select count(*)
      into v_count
      from enrollments
     where course_id = 115
       and status    = 'Active';

    dbms_output.put_line('G9 ' || v_rows || ' course updated, Active enrollments: ' || v_count);
    if v_rows = 1 then
      dbms_output.put_line('G9 PASS');
    else
      dbms_output.put_line('G9 FAIL');
    end if;
  exception
    when others then
      dbms_output.put_line('G9 FAIL: ' || sqlerrm);
  end;

  -- G10: one more student in the full course
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1020, 115);
    dbms_output.put_line('G10 FAIL: no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_course_full then
        dbms_output.put_line('G10 PASS: ' || sqlerrm);

        select count(*)
          into v_count
          from enrollments
         where student_id = 1020
           and course_id  = 115;
        dbms_output.put_line('G10 rows left for student 1020 in course 115: ' || v_count
                             || case when v_count = 0 then ' (insert undone)' end);
      else
        dbms_output.put_line('G10 FAIL: ' || sqlerrm);
      end if;
  end;

  -- G11: capacity below the Active enrollments
  begin
    update courses
       set max_students = 2
     where course_id = 115;
    dbms_output.put_line('G11 FAIL: no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_capacity_too_low then
        dbms_output.put_line('G11 PASS: ' || sqlerrm);
      else
        dbms_output.put_line('G11 FAIL: ' || sqlerrm);
      end if;
  end;

  -- G12: score is rounded and the grade follows it
  begin
    update enrollments
       set score = 87.3
     where enrollment_id = v_g5_id;

    select score, grade
      into v_score, v_grade
      from enrollments
     where enrollment_id = v_g5_id;

    dbms_output.put_line('G12 enrollment ' || v_g5_id || ' stored as ' || v_score || ', grade ' || v_grade);
    if v_score = 87.5 and v_grade = 'B' then
      dbms_output.put_line('G12 PASS');
    else
      dbms_output.put_line('G12 FAIL');
    end if;
  exception
    when others then
      dbms_output.put_line('G12 FAIL: ' || sqlerrm);
  end;

  -- G13: score above 100
  begin
    update enrollments
       set score = 105
     where enrollment_id = 5;
    dbms_output.put_line('G13 FAIL: no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_invalid_score then
        dbms_output.put_line('G13 PASS: ' || sqlerrm);
      else
        dbms_output.put_line('G13 FAIL: ' || sqlerrm);
      end if;
  end;

  -- G14: grade changed on its own
  begin
    update enrollments
       set grade = 'A'
     where enrollment_id = 5;
    dbms_output.put_line('G14 FAIL: no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_grade_change then
        dbms_output.put_line('G14 PASS: ' || sqlerrm);
      else
        dbms_output.put_line('G14 FAIL: ' || sqlerrm);
      end if;
  end;

  -- G15: course that still has enrollments
  begin
    delete from courses
     where course_id = 101;
    dbms_output.put_line('G15 FAIL: no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_course_in_use then
        dbms_output.put_line('G15 PASS: ' || sqlerrm);
      else
        dbms_output.put_line('G15 FAIL: ' || sqlerrm);
      end if;
  end;

  -- G16: maintenance mode blocks changes (switched off again in both cases)
  begin
    trg_support_pkg.set_maintenance_mode(true);

    delete from enrollments
     where enrollment_id = 75;

    trg_support_pkg.set_maintenance_mode(false);
    dbms_output.put_line('G16 FAIL: no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_maintenance_mode then
        dbms_output.put_line('G16 PASS: ' || sqlerrm);
      else
        dbms_output.put_line('G16 FAIL: ' || sqlerrm);
      end if;
      trg_support_pkg.set_maintenance_mode(false);
  end;

  -- G17: audit rows of this run, by action
  -- expected U = G1 rows + G7 dropped rows + the G12 update
  begin
    select count(case action when 'I' then 1 end),
           count(case action when 'U' then 1 end),
           count(case action when 'D' then 1 end)
      into v_ins, v_upd, v_del
      from enrollment_audit
     where changed_at >= v_start;

    dbms_output.put_line('G17 I = ' || v_ins || ', U = ' || v_upd || ', D = ' || v_del
                         || ' (expected I = 1, U = ' || (v_g1_rows + v_g7_dropped + 1)
                         || ', D = 0)');
    if v_ins = 1 and v_upd = v_g1_rows + v_g7_dropped + 1 and v_del = 0 then
      dbms_output.put_line('G17 PASS');
    else
      dbms_output.put_line('G17 FAIL');
    end if;
  exception
    when others then
      dbms_output.put_line('G17 FAIL: ' || sqlerrm);
  end;

  dbms_output.put_line('');
  report_pkg.audit_report(v_start);
end;
/

rollback;

-- G18: after the ROLLBACK everything is back to how it was before the test
select (select count(*) from enrollments)                        as enrollments,
       :b_enrollments                                            as enrollments_before,
       (select count(*) from students)                           as students,
       :b_students                                               as students_before,
       (select max_students from courses where course_id = 115)  as max_115,
       :b_max_115                                                as max_115_before,
       (select count(*) from enrollment_audit)                   as audit_rows,
       :b_audit                                                  as audit_rows_before,
       case
         when (select count(*) from enrollments)                       = :b_enrollments
          and (select count(*) from students)                          = :b_students
          and (select max_students from courses where course_id = 115) = :b_max_115
          and (select count(*) from enrollment_audit)                  = :b_audit
         then 'G18 PASS'
         else 'G18 FAIL'
       end                                                       as g18
  from dual;

-- the changed rows are back too
select student_id, status
  from students
 where student_id in (1001, 1049)
 order by student_id;

select enrollment_id, student_id, course_id, status, score, grade
  from enrollments
 where student_id = 1049
    or (student_id = 1010 and course_id = 103)
    or enrollment_id in (5, 75)
 order by enrollment_id;
