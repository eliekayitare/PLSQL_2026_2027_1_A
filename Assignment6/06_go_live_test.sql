-- ============================================================
-- Assignment 6 | Phase 5: Go-Live test
-- Author: Rugema Bill Gates | ID: 28293
-- ============================================================
SET SERVEROUTPUT ON;
set autocommit off
set define off;

prompt ================= G1: regrade every scored enrollment =================
begin
  update enrollments set score = score where score is not null;
  dbms_output.put_line('G1 PASS: ' || sql%rowcount || ' rows updated');
exception when others then
  dbms_output.put_line('G1 FAIL: ' || sqlerrm);
end;
/

prompt Mismatch count after G1:
select count(*) as grade_mismatches
from   enrollments e
where  e.score is not null
and    (e.grade is null or e.grade <> reg_util_pkg.letter_grade(e.score));

prompt ================= G2: messy student =================
begin
  insert into students (student_id, first_name, last_name, email)
  values (student_seq.nextval, '  jane ', ' DOE', 'Jane.Doe@Email.com');
  dbms_output.put_line('G2 PASS: inserted');
exception when others then
  dbms_output.put_line('G2 FAIL: ' || sqlerrm);
end;
/

prompt G2 stored values:
select student_id, first_name, last_name, email, status
from   students
where  email = 'jane.doe@email.com';

prompt ================= G3: bad e-mail =================
begin
  insert into students (student_id, first_name, last_name, email)
  values (student_seq.nextval, 'john', 'SMITH', 'jane.doe-at-email');
  dbms_output.put_line('G3 FAIL: no error raised');
exception when others then
  if sqlcode = trg_support_pkg.c_err_invalid_student then
    dbms_output.put_line('G3 PASS: ' || sqlerrm);
  else
    dbms_output.put_line('G3 FAIL: ' || sqlerrm);
  end if;
end;
/

prompt ================= G4: invalid status =================
begin
  update students set status = 'Expelled' where student_id = 1001;
  dbms_output.put_line('G4 FAIL: no error raised');
exception when others then
  if sqlcode = trg_support_pkg.c_err_invalid_student then
    dbms_output.put_line('G4 PASS: ' || sqlerrm);
  else
    dbms_output.put_line('G4 FAIL: ' || sqlerrm);
  end if;
end;
/

prompt ================= G5: no date, no status =================
begin
  insert into enrollments (enrollment_id, student_id, course_id)
  values (enrollment_seq.nextval, 1010, 103);
  dbms_output.put_line('G5 PASS: inserted');
exception when others then
  dbms_output.put_line('G5 FAIL: ' || sqlerrm);
end;
/

prompt G5 defaults filled:
select enrollment_id, student_id, course_id, enrollment_date, status
from   enrollments
where  student_id = 1010 and course_id = 103;

prompt ================= G6: 500-level with low GPA =================
begin
  insert into enrollments (enrollment_id, student_id, course_id)
  values (enrollment_seq.nextval, 1016, 110);
  dbms_output.put_line('G6 FAIL: no error raised');
exception when others then
  if sqlcode = trg_support_pkg.c_err_gpa_too_low then
    dbms_output.put_line('G6 PASS: ' || sqlerrm);
  else
    dbms_output.put_line('G6 FAIL: ' || sqlerrm);
  end if;
end;
/

prompt ================= G7: suspend student 1049 =================
begin
  update students set status = 'Suspended' where student_id = 1049;
  dbms_output.put_line('G7 PASS: student 1049 suspended');
exception when others then
  dbms_output.put_line('G7 FAIL: ' || sqlerrm);
end;
/

prompt G7 cascade check:
select enrollment_id, student_id, status
from   enrollments
where  student_id = 1049;

prompt ================= G8: enroll suspended student =================
begin
  insert into enrollments (enrollment_id, student_id, course_id)
  values (enrollment_seq.nextval, 1049, 105);
  dbms_output.put_line('G8 FAIL: no error raised');
exception when others then
  if sqlcode = trg_support_pkg.c_err_student_not_active then
    dbms_output.put_line('G8 PASS: ' || sqlerrm);
  else
    dbms_output.put_line('G8 FAIL: ' || sqlerrm);
  end if;
end;
/

prompt ================= G9: lower course 115 to its current active count =================
DECLARE
  v_active number;
begin
  select count(*) into v_active
  from   enrollments
  where  course_id = 115 and status = 'Active';
  update courses set max_students = v_active where course_id = 115;
  dbms_output.put_line('G9 PASS: course 115 max_students = ' || v_active);
exception when others then
  dbms_output.put_line('G9 FAIL: ' || sqlerrm);
end;
/

prompt ================= G10: one more than capacity =================
-- Use the student and course specified in G10
begin
  insert into enrollments (enrollment_id, student_id, course_id)
  values (enrollment_seq.nextval, 1020, 115);
  dbms_output.put_line('G10 FAIL: no error raised');
exception when others then
  if sqlcode = trg_support_pkg.c_err_course_full then
    dbms_output.put_line('G10 PASS: ' || sqlerrm);
  else
    dbms_output.put_line('G10 FAIL: ' || sqlerrm);
  end if;
end;
/

prompt ================= G11: set capacity one seat too low =================
DECLARE
  v_active number;
begin
  select count(*) into v_active
  from   enrollments
  where  course_id = 115 and status = 'Active';
  update courses set max_students = v_active - 1 where course_id = 115;
  dbms_output.put_line('G11 FAIL: no error raised');
exception when others then
  if sqlcode = trg_support_pkg.c_err_capacity_too_low then
    dbms_output.put_line('G11 PASS: ' || sqlerrm);
  else
    dbms_output.put_line('G11 FAIL: ' || sqlerrm);
  end if;
end;
/

prompt ================= G12: score 87.3 -> 87.5, grade B =================
DECLARE
  v_eid number;
  v_score number;
  v_grade varchar2(10);
begin
  select max(enrollment_id) into v_eid
  from   enrollments
  where  student_id = 1010 and course_id = 103;
  update enrollments set score = 87.3 where enrollment_id = v_eid;
  if sql%rowcount = 1 then
    select score, grade into v_score, v_grade from enrollments where enrollment_id = v_eid;
    if v_score = 87.5 and v_grade = 'B' then
      dbms_output.put_line('G12 PASS: 87.5 (B)');
    else
      dbms_output.put_line('G12 FAIL: incorrect stored values');
    end if;
  else
    dbms_output.put_line('G12 FAIL: enrollment not found');
  end if;
exception when others then
  dbms_output.put_line('G12 FAIL: ' || sqlerrm);
end;
/

prompt G12 stored values:
select enrollment_id, score, grade
from   enrollments
where  student_id = 1010 and course_id = 103;

prompt ================= G13: score 105 =================
begin
  update enrollments set score = 105 where enrollment_id = 5;
  dbms_output.put_line('G13 FAIL: no error raised');
exception when others then
  if sqlcode = trg_support_pkg.c_err_invalid_score then
    dbms_output.put_line('G13 PASS: ' || sqlerrm);
  else
    dbms_output.put_line('G13 FAIL: ' || sqlerrm);
  end if;
end;
/

prompt ================= G14: grade changed alone =================
begin
  update enrollments set grade = 'A' where enrollment_id = 5;
  dbms_output.put_line('G14 FAIL: no error raised');
exception when others then
  if sqlcode = trg_support_pkg.c_err_grade_change then
    dbms_output.put_line('G14 PASS: ' || sqlerrm);
  else
    dbms_output.put_line('G14 FAIL: ' || sqlerrm);
  end if;
end;
/

prompt ================= G15: delete course in use =================
begin
  delete from courses where course_id = 101;
  dbms_output.put_line('G15 FAIL: no error raised');
exception when others then
  if sqlcode = trg_support_pkg.c_err_course_in_use then
    dbms_output.put_line('G15 PASS: ' || sqlerrm);
  else
    dbms_output.put_line('G15 FAIL: ' || sqlerrm);
  end if;
end;
/

prompt ================= G16: maintenance mode =================
begin
  trg_support_pkg.set_maintenance_mode(true);
  begin
    delete from enrollments where enrollment_id = 75;
    dbms_output.put_line('G16 FAIL: no error raised');
  exception when others then
    if sqlcode = trg_support_pkg.c_err_maintenance_mode then
      dbms_output.put_line('G16 PASS: ' || sqlerrm);
    else
      dbms_output.put_line('G16 FAIL: ' || sqlerrm);
    end if;
  end;
  trg_support_pkg.set_maintenance_mode(false);
end;
/

prompt ================= Audit report from report_pkg =================
begin
  report_pkg.audit_report;
end;
/

prompt ================= G17: audit counts by action =================
select action, count(*) as n
from   enrollment_audit
group  by action
order  by action;

prompt ================= Baseline query 1 again (should be 0) =================
select count(*) as grade_mismatches
from   enrollments e
where  e.score is not null
and    (e.grade is null or e.grade <> reg_util_pkg.letter_grade(e.score));

prompt ================= ROLLBACK and G18 verify =================
rollback;

select count(*) as enrollments_count from enrollments;
select count(*) as students_count    from students;
select max_students as course_115_max from courses where course_id = 115;
select count(*) as audit_rows        from enrollment_audit;


select student_id, status from students where student_id = 1049;
select enrollment_id, status from enrollments where enrollment_id = 59;
