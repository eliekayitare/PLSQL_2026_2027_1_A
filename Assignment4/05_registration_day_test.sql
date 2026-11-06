-- =====================================================================
-- Assignment 4 - Phase 4: Registration Day integration test
-- Author : Shema Remy   ID: 29059
-- One transaction, no COMMIT, ends with ROLLBACK: safe to re-run.
-- =====================================================================
set serveroutput on

declare
  v_msg    varchar2(200);
  v_enr_id enrollments.enrollment_id%type;
  v_old    students.gpa%type;
  v_new    students.gpa%type;
begin
  dbms_output.put_line('===== STEP 1: Test conditions =====');
  update students set status = 'Suspended' where student_id = 1049;
  update courses  set max_students = 3     where course_id = 115;
  dbms_output.put_line('Student 1049 suspended; course 115 max_students = 3');

  dbms_output.put_line(' ');
  dbms_output.put_line('===== STEP 2: Enrollment requests =====');
  for r in (select n, test_id, sid, cid
            from (select 1 as n, 'T1' as test_id, 1010 as sid, 103 as cid from dual union all
                  select 2, 'T2', 1001, 101 from dual union all
                  select 3, 'T3', 1016, 110 from dual union all
                  select 4, 'T4', 1049, 104 from dual union all
                  select 5, 'T5', 1020, 115 from dual union all
                  select 6, 'T6', 9999, 101 from dual union all
                  select 7, 'T7', 1030, 999 from dual)
            order by n)
  loop
    pr_enroll_student(r.sid, r.cid, v_msg);
    dbms_output.put_line(r.test_id || ' (' || r.sid || ' in ' || r.cid || '): ' || v_msg);
  end loop;

  dbms_output.put_line(' ');
  dbms_output.put_line('===== STEP 3: Scores =====');
  select enrollment_id into v_enr_id
  from   enrollments
  where  student_id = 1010 and course_id = 103;

  pr_record_score(v_enr_id, 87.3, v_msg);
  dbms_output.put_line('T8  (1010 in 103, 87.3)  : ' || v_msg);
  pr_record_score(3, 91.2, v_msg);
  dbms_output.put_line('T9  (enrollment 3, 91.2) : ' || v_msg);
  pr_record_score(5, 105, v_msg);
  dbms_output.put_line('T10 (enrollment 5, 105)  : ' || v_msg);
  pr_record_score(9999, 80, v_msg);
  dbms_output.put_line('T11 (enrollment 9999, 80): ' || v_msg);

  dbms_output.put_line(' ');
  dbms_output.put_line('===== STEP 4: GPA recalculation =====');
  pr_recalculate_gpa(1001, v_old, v_new);
  dbms_output.put_line('T12 (1001): ' || v_old || ' -> ' || v_new);
  pr_recalculate_gpa(1010, v_old, v_new);
  dbms_output.put_line('T13 (1010): ' || v_old || ' -> ' || v_new);

  dbms_output.put_line(' ');
  dbms_output.put_line('===== STEP 5: Course report =====');
  pr_course_report('Computer Science');
end;
/

-- ---------- Verification Queries ----------

-- Check summary of logged actions
select action, count(*) as rows_logged
from   registrar_log
group by action
order by action;

-- View details of current log entries
select log_id, action, student_id, course_id, details, logged_by, logged_at
from   registrar_log
order by log_id;

-- Check status of all compiled stored routines
select object_name, object_type, status
from   user_objects
where  object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;

-- Roll back all test modifications (R9 compliance)
rollback;

-- Confirm rollback successful
select count(*) as enrollments_after_rollback from enrollments;
select count(*) as total_log_rows from registrar_log;
select student_id, status, gpa from students where student_id in (1001, 1010, 1049);
select course_id, max_students from courses where course_id = 115;