-- ===========================================
-- PHASE 5.1: Go-Live test (G1 to G18)
-- Plain INSERT / UPDATE / DELETE statements, no registrar_pkg procedures:
-- the rules must hold even when someone bypasses the module.
-- Author : AHISHAKIYE Levis | ID: 27972
-- Run as : lecturer @ XEPDB1 (needs scripts 01 to 05). Run in ONE session, do not COMMIT.
-- ===========================================
set serveroutput on size unlimited
set linesize 200
set pagesize 100

-- State before the test (compare with G18)
select (select count(*) from enrollments)                         as enrollments_before,
       (select count(*) from students)                            as students_before,
       (select max_students from courses where course_id = 115)   as seats_course_115,
       (select count(*) from enrollment_audit)                    as audit_before
from   dual;

declare
  v_rows        pls_integer;
  v_cnt         number;
  v_new_student students.student_id%type;
  v_g5          enrollments.enrollment_id%type;     -- the enrollment created in G5
  v_text        varchar2(200);
  v_score       enrollments.score%type;
  v_grade       enrollments.grade%type;
  v_code        number;
  v_msg         varchar2(500);
  v_i           number;
  v_u           number;
  v_d           number;
begin
  dbms_output.put_line('===== GO-LIVE TEST =====');

  -- G1: UPDATE score = score on every graded enrollment
  begin
    update enrollments set score = score where score is not null;
    v_rows := sql%rowcount;
    select count(*) into v_cnt
    from   enrollments e
    where  e.score is not null
    and    nvl(e.grade, '~') <> case when e.score >= 90 then 'A'
                                     when e.score >= 80 then 'B'
                                     when e.score >= 70 then 'C'
                                     when e.score >= 60 then 'D'
                                     else 'F' end;
    dbms_output.put_line('G1  | ' || v_rows || ' rows updated | grade mismatches now: ' || v_cnt ||
                         ' | ' || case when v_cnt = 0 then 'PASS' else 'FAIL' end);
  exception
    when others then
      dbms_output.put_line('G1  | FAIL | ' || sqlerrm);
  end;

  -- G2: student with untidy name and e-mail, no status
  begin
    insert into students (student_id, first_name, last_name, email)
    values (student_seq.nextval, ' jane ', ' DOE', 'Jane.Doe@Email.com')
    returning student_id into v_new_student;
    select first_name || ' / ' || last_name || ' / ' || email || ' / ' || status
    into   v_text
    from   students where student_id = v_new_student;
    dbms_output.put_line('G2  | stored as ' || v_text || ' | ' ||
      case when v_text = 'Jane / Doe / jane.doe@email.com / Active' then 'PASS' else 'FAIL' end);
  exception
    when others then
      dbms_output.put_line('G2  | FAIL | ' || sqlerrm);
  end;

  -- G3: invalid e-mail
  begin
    insert into students (student_id, first_name, last_name, email)
    values (student_seq.nextval, 'Bad', 'Email', 'jane.doe-at-email');
    dbms_output.put_line('G3  | FAIL | no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_invalid_student then
        dbms_output.put_line('G3  | PASS | ' || sqlerrm);
      else
        dbms_output.put_line('G3  | FAIL | ' || sqlerrm);
      end if;
  end;

  -- G4: invalid status
  begin
    update students set status = 'Expelled' where student_id = 1001;
    dbms_output.put_line('G4  | FAIL | no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_invalid_student then
        dbms_output.put_line('G4  | PASS | ' || sqlerrm);
      else
        dbms_output.put_line('G4  | FAIL | ' || sqlerrm);
      end if;
  end;

  -- G5: enrollment without date and status (explicit NULLs, so the table defaults do not hide the trigger)
  begin
    insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    values (enrollment_seq.nextval, 1010, 103, null, null)
    returning enrollment_id into v_g5;
    select to_char(enrollment_date, 'YYYY-MM-DD') || ' / ' || status
    into   v_text
    from   enrollments where enrollment_id = v_g5;
    dbms_output.put_line('G5  | enrollment ' || v_g5 || ' stored with ' || v_text || ' | ' ||
      case when v_text = to_char(sysdate, 'YYYY-MM-DD') || ' / Active' then 'PASS' else 'FAIL' end);
  exception
    when others then
      dbms_output.put_line('G5  | FAIL | ' || sqlerrm);
  end;

  -- G6: 500-level course, student with a low GPA
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1016, 110);
    dbms_output.put_line('G6  | FAIL | no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_gpa_too_low then
        dbms_output.put_line('G6  | PASS | ' || sqlerrm);
      else
        dbms_output.put_line('G6  | FAIL | ' || sqlerrm);
      end if;
  end;

  -- G7: student 1049 stops being Active: the cascade drops the Active enrollments
  begin
    update students set status = 'Suspended' where student_id = 1049;
    select count(*) into v_cnt
    from   enrollments
    where  student_id = 1049 and status = trg_support_pkg.c_enrollment_dropped;
    dbms_output.put_line('G7  | enrollments of student 1049 now Dropped: ' || v_cnt || ' | ' ||
                         case when v_cnt = 1 then 'PASS' else 'FAIL' end);
  exception
    when others then
      dbms_output.put_line('G7  | FAIL | ' || sqlerrm);
  end;

  -- G8: the Suspended student tries to enroll
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1049, 105);
    dbms_output.put_line('G8  | FAIL | no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_student_not_active then
        dbms_output.put_line('G8  | PASS | ' || sqlerrm);
      else
        dbms_output.put_line('G8  | FAIL | ' || sqlerrm);
      end if;
  end;

  -- G9: capacity of course 115 set equal to its Active enrollments
  begin
    update courses set max_students = 3 where course_id = 115;
    v_rows := sql%rowcount;
    select count(*) into v_cnt
    from   enrollments
    where  course_id = 115 and status = reg_constants_pkg.c_enrollment_active;
    dbms_output.put_line('G9  | allowed, course 115 has ' || v_cnt || ' Active enrollments, max 3 | ' ||
                         case when v_rows = 1 then 'PASS' else 'FAIL' end);
  exception
    when others then
      dbms_output.put_line('G9  | FAIL | ' || sqlerrm);
  end;

  -- G10: one enrollment too many in course 115
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1020, 115);
    dbms_output.put_line('G10 | FAIL | no error was raised');
  exception
    when others then
      v_code := sqlcode;
      v_msg  := sqlerrm;
      select count(*) into v_cnt from enrollments where student_id = 1020 and course_id = 115;
      if v_code = trg_support_pkg.c_err_course_full then
        dbms_output.put_line('G10 | PASS | ' || v_msg);
        dbms_output.put_line('G10 | rows of student 1020 in course 115 after the error: ' || v_cnt ||
                             ' (insert undone)');
      else
        dbms_output.put_line('G10 | FAIL | ' || v_msg);
      end if;
  end;

  -- G11: capacity below the Active enrollments
  begin
    update courses set max_students = 2 where course_id = 115;
    dbms_output.put_line('G11 | FAIL | no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_capacity_too_low then
        dbms_output.put_line('G11 | PASS | ' || sqlerrm);
      else
        dbms_output.put_line('G11 | FAIL | ' || sqlerrm);
      end if;
  end;

  -- G12: score 87.3 on the enrollment created in G5
  begin
    update enrollments set score = 87.3 where enrollment_id = v_g5;
    select score, grade into v_score, v_grade from enrollments where enrollment_id = v_g5;
    dbms_output.put_line('G12 | enrollment ' || v_g5 || ' stored as score ' || v_score ||
                         ', grade ' || v_grade || ' | ' ||
                         case when v_score = 87.5 and v_grade = 'B' then 'PASS' else 'FAIL' end);
  exception
    when others then
      dbms_output.put_line('G12 | FAIL | ' || sqlerrm);
  end;

  -- G13: score out of range
  begin
    update enrollments set score = 105 where enrollment_id = 5;
    dbms_output.put_line('G13 | FAIL | no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_invalid_score then
        dbms_output.put_line('G13 | PASS | ' || sqlerrm);
      else
        dbms_output.put_line('G13 | FAIL | ' || sqlerrm);
      end if;
  end;

  -- G14: grade changed on its own
  begin
    update enrollments set grade = 'A' where enrollment_id = 5;
    dbms_output.put_line('G14 | FAIL | no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_grade_change then
        dbms_output.put_line('G14 | PASS | ' || sqlerrm);
      else
        dbms_output.put_line('G14 | FAIL | ' || sqlerrm);
      end if;
  end;

  -- G15: delete a course that has enrollments
  begin
    delete from courses where course_id = 101;
    dbms_output.put_line('G15 | FAIL | no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_course_in_use then
        dbms_output.put_line('G15 | PASS | ' || sqlerrm);
      else
        dbms_output.put_line('G15 | FAIL | ' || sqlerrm);
      end if;
  end;

  -- G16: maintenance mode on, delete, maintenance mode off
  trg_support_pkg.set_maintenance_mode(true);
  begin
    delete from enrollments where enrollment_id = 75;
    dbms_output.put_line('G16 | FAIL | no error was raised');
  exception
    when others then
      if sqlcode = trg_support_pkg.c_err_maintenance_mode then
        dbms_output.put_line('G16 | PASS | ' || sqlerrm);
      else
        dbms_output.put_line('G16 | FAIL | ' || sqlerrm);
      end if;
  end;
  trg_support_pkg.set_maintenance_mode(false);
  dbms_output.put_line('G16 | maintenance mode switched off again: ' ||
    case when trg_support_pkg.is_maintenance_mode then 'FAIL (still on)' else 'OK' end);

  -- G17: audit rows of this run, by action
  begin
    select count(case when action = 'I' then 1 end),
           count(case when action = 'U' then 1 end),
           count(case when action = 'D' then 1 end)
    into   v_i, v_u, v_d
    from   enrollment_audit;
    dbms_output.put_line('G17 | audit rows: I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d || ' | ' ||
      case when v_i = 1 and v_u = 73 and v_d = 0 then 'PASS' else 'DIFFERENT FROM EXPECTED (I=1, U=73, D=0)' end);
  exception
    when others then
      dbms_output.put_line('G17 | FAIL | ' || sqlerrm);
  end;

  -- the audit report, before the end of the transaction
  report_pkg.audit_report;
end;
/

-- G18: ROLLBACK, then prove with SQL that the data is back as it was
rollback;

select (select count(*) from enrollments)                         as enrollments_after,
       (select count(*) from students)                            as students_after,
       (select max_students from courses where course_id = 115)   as seats_course_115,
       (select count(*) from enrollment_audit)                    as audit_after,
       (select count(*) from students where email = 'jane.doe@email.com') as jane_rows
from   dual;
