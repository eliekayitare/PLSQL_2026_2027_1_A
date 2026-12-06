-- ===========================================
-- SCRIPT  : 06_go_live_test.sql
-- Phase   : 5.1 - Go-Live test (G1 to G18)
-- Purpose : attack ENROLLMENTS, STUDENTS and COURSES with plain SQL (no
--           registrar_pkg) to prove the triggers enforce R1-R11. All tests
--           run in ONE transaction, the audit report is printed, then
--           everything is rolled back and proved with SQL.
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
SET SERVEROUTPUT ON

declare
  v_student   number;
  v_bad       number;
  v_eid       number;
  n           number;
  v_expected  number;
  v_score     number;
  v_grade     varchar2(10);
  v_status    varchar2(30);
  v_date      date;
  v_name      varchar2(200);
  v_before    number;
  v_old_score number;
  v_old_grade varchar2(10);
  v_since     timestamp := systimestamp;

  procedure check_result(p_test varchar2, p_ok boolean, p_detail varchar2 default null) is
  begin
    dbms_output.put_line(p_test || case when p_ok then ' PASS: ' else ' FAIL: ' end || p_detail);
  end;
begin
  trg_support_pkg.set_maintenance_mode(false);

  -- New student IDs are derived, not typed.
  select nvl(max(student_id), 0) + 1 into v_student from students;
  v_bad := v_student + 1;

  -- G1: no-op update of every graded enrollment; grades must all be right afterwards.
  begin
    select count(*) into v_expected from enrollments where score is not null;
    update enrollments set score = score where score is not null;
    v_before := sql%rowcount;
    select count(*) into n
    from enrollments
    where score is not null and nvl(grade, '?') <> reg_util_pkg.letter_grade(score);
    check_result('G1', v_before = v_expected and n = 0,
                 'Updated=' || v_before || ' (expected ' || v_expected || '), mismatches=' || n);
  exception when others then check_result('G1', false, sqlerrm);
  end;

  -- G2: R1 cleaning and default status
  begin
    insert into students (student_id, first_name, last_name, email, status)
    values (v_student, '  jane ', ' DOE', 'Jane.Doe@Email.com', null);
    select first_name || '/' || last_name || '/' || email || '/' || status
    into v_name
    from students
    where student_id = v_student;
    check_result('G2', v_name = 'Jane/Doe/jane.doe@email.com/Active', v_name);
  exception when others then check_result('G2', false, sqlerrm);
  end;

  -- G3: invalid e-mail
  begin
    insert into students (student_id, first_name, last_name, email, status)
    values (v_bad, '  jane ', ' DOE', 'jane.doe-at-email', null);
    check_result('G3', false, 'Expected error not raised');
  exception when others then
    check_result('G3', sqlcode = trg_support_pkg.c_err_invalid_student, sqlerrm);
  end;

  -- G4: invalid status
  begin
    update students set status = 'Expelled' where student_id = 1001;
    check_result('G4', false, 'Expected error not raised');
  exception when others then
    check_result('G4', sqlcode = trg_support_pkg.c_err_invalid_student, sqlerrm);
  end;

  -- G5: R2 defaults (v_eid is found with SQL and reused in G12)
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1010, 103);
    select enrollment_id, status, enrollment_date
    into v_eid, v_status, v_date
    from enrollments
    where student_id = 1010 and course_id = 103;
    check_result('G5', v_status = 'Active' and trunc(v_date) = trunc(sysdate),
                 'ID=' || v_eid || ', status=' || v_status || ', date=' || to_char(v_date, 'YYYY-MM-DD'));
  exception when others then check_result('G5', false, sqlerrm);
  end;

  -- G6: R11 GPA too low for a 500-level course
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1016, 110);
    check_result('G6', false, 'Expected error not raised');
  exception when others then
    check_result('G6', sqlcode = trg_support_pkg.c_err_gpa_too_low, sqlerrm);
  end;

  -- G7: R8 cascade (the trigger also prints "Dropped enrollments: n")
  begin
    select count(*) into v_before from enrollments where student_id = 1049 and status = 'Active';
    update students set status = 'Suspended' where student_id = 1049;
    select count(*) into n from enrollments where student_id = 1049 and status = 'Active';
    check_result('G7', n = 0, 'Active before=' || v_before || ', remaining active=' || n);
  exception when others then check_result('G7', false, sqlerrm);
  end;

  -- G8: R3 student not active
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1049, 105);
    check_result('G8', false, 'Expected error not raised');
  exception when others then
    check_result('G8', sqlcode = trg_support_pkg.c_err_student_not_active, sqlerrm);
  end;

  -- G9: lower the capacity of course 115 to its current Active count
  begin
    update courses set max_students = 3 where course_id = 115;
    check_result('G9', sql%rowcount = 1, 'Capacity set to 3');
  exception when others then check_result('G9', false, sqlerrm);
  end;

  -- G10: R4 course full (the insert is undone)
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1020, 115);
    check_result('G10', false, 'Expected error not raised');
  exception when others then
    check_result('G10', sqlcode = trg_support_pkg.c_err_course_full, sqlerrm);
  end;

  -- G11: R9 capacity below current Active enrollments
  begin
    update courses set max_students = 2 where course_id = 115;
    check_result('G11', false, 'Expected error not raised');
  exception when others then
    check_result('G11', sqlcode = trg_support_pkg.c_err_capacity_too_low, sqlerrm);
  end;

  -- G12: R5 rounding and grade
  begin
    update enrollments set score = 87.3 where enrollment_id = v_eid;
    select score, grade into v_score, v_grade from enrollments where enrollment_id = v_eid;
    check_result('G12', v_score = 87.5 and v_grade = 'B', v_score || ' ' || v_grade);
  exception when others then check_result('G12', false, sqlerrm);
  end;

  -- Remember enrollment 5 so G13/G14 can prove it was not changed.
  select score, grade into v_old_score, v_old_grade from enrollments where enrollment_id = 5;

  -- G13: R5 invalid score
  begin
    update enrollments set score = 105 where enrollment_id = 5;
    check_result('G13', false, 'Expected error not raised');
  exception when others then
    check_result('G13', sqlcode = trg_support_pkg.c_err_invalid_score, sqlerrm);
  end;

  -- G14: R6 grade changed on its own
  begin
    update enrollments set grade = 'A' where enrollment_id = 5;
    check_result('G14', false, 'Expected error not raised');
  exception when others then
    check_result('G14', sqlcode = trg_support_pkg.c_err_grade_change, sqlerrm);
  end;

  -- G15: R9 course in use
  begin
    delete from courses where course_id = 101;
    check_result('G15', false, 'Expected error not raised');
  exception when others then
    check_result('G15', sqlcode = trg_support_pkg.c_err_course_in_use, sqlerrm);
  end;

  -- G16: R10 maintenance mode on, delete, mode off
  trg_support_pkg.set_maintenance_mode(true);
  begin
    delete from enrollments where enrollment_id = 75;
    check_result('G16', false, 'Expected error not raised');
  exception when others then
    check_result('G16', sqlcode = trg_support_pkg.c_err_maintenance_mode, sqlerrm);
  end;
  trg_support_pkg.set_maintenance_mode(false);

  -- Enrollment 5 must have the same score and grade as before G13/G14.
  select count(*) into n
  from enrollments
  where enrollment_id = 5
  and decode(score, v_old_score, 1, 0) = 1
  and decode(grade, v_old_grade, 1, 0) = 1;
  dbms_output.put_line('G13/G14 unchanged compared with pre-rejection values: ' || n);

  -- Audit report for this run, before the rollback.
  report_pkg.audit_report(v_since);
end;
/

-- G17: audit rows by action for this run (expected I=1, U=73, D=0)
select action, count(*) as audit_rows
from enrollment_audit
group by action
order by action;

select case when count(case when action = 'I' then 1 end) = 1
             and count(case when action = 'U' then 1 end) = 73
             and count(case when action = 'D' then 1 end) = 0
            then 'G17 PASS' else 'G17 FAIL' end as result
from enrollment_audit;

rollback;

-- G18: the data must be back to its original state
select count(*) as enrollment_rows from enrollments;
select count(*) as student_rows    from students;
select count(*) as audit_rows      from enrollment_audit;
select max_students from courses where course_id = 115;
select status from students where student_id = 1049;

select case when (select count(*) from enrollments) = 75
             and (select count(*) from students) = 50
             and (select count(*) from enrollment_audit) = 0
             and (select max_students from courses where course_id = 115) = 35
            then 'G18 PASS' else 'G18 FAIL' end as result
from dual;
