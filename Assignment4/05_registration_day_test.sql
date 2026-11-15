-- INSY 8311 - Assignment 4: Registrar Module
-- Phase 4: Registration Day integration test
-- Author: Rugema Bill Gates | ID: 28293
-- everything is one transaction and it ends with rollback,
-- so the script can be run again and again with the same result

set serveroutput on;

declare
  v_start_log_id registrar_log.log_id%type;
  v_message varchar2(200);
  v_new_enrollment_id enrollments.enrollment_id%type;
  v_old_gpa students.gpa%type;
  v_new_gpa students.gpa%type;
  v_invalid number := 0;
begin
  -- last log id before the test, so step 6 only counts this run
  select nvl(max(log_id), 0) into v_start_log_id
  from registrar_log;

  -- step 1: test conditions
  dbms_output.put_line('--- Step 1: test conditions ---');
  update students set status = 'Suspended' where student_id = 1049;
  update courses set max_students = 3 where course_id = 115;
  dbms_output.put_line('Student 1049 suspended, course 115 limited to 3 seats');

  -- step 2: the 7 requests (T1 to T7), cursor for loop over a query
  dbms_output.put_line('--- Step 2: enrollment requests ---');
  for req in (
    select * from (
      select 1 as req_no, 1010 as student_id, 103 as course_id from dual union all
      select 2, 1001, 101 from dual union all
      select 3, 1016, 110 from dual union all
      select 4, 1049, 104 from dual union all
      select 5, 1020, 115 from dual union all
      select 6, 9999, 101 from dual union all
      select 7, 1030, 999 from dual
    )
    order by req_no
  ) loop
    pr_enroll_student(req.student_id, req.course_id, v_message);
    dbms_output.put_line('T' || req.req_no || ' (student ' || req.student_id ||
                         ', course ' || req.course_id || '): ' || v_message);
  end loop;

  -- step 3: scores (T8 to T11)
  dbms_output.put_line('--- Step 3: scores ---');

  -- enrollment id of the new enrollment, found with sql
  select enrollment_id into v_new_enrollment_id
  from enrollments
  where student_id = 1010 and course_id = 103;

  pr_record_score(v_new_enrollment_id, 87.3, v_message);
  dbms_output.put_line('T8  (87.3 for 1010 in 103) : ' || v_message);

  pr_record_score(3, 91.2, v_message);
  dbms_output.put_line('T9  (91.2 for enrollment 3): ' || v_message);

  pr_record_score(5, 105, v_message);
  dbms_output.put_line('T10 (105 for enrollment 5) : ' || v_message);

  pr_record_score(9999, 80, v_message);
  dbms_output.put_line('T11 (80 for enrollment 9999): ' || v_message);

  -- step 4: gpa (T12, T13)
  dbms_output.put_line('--- Step 4: GPA ---');

  pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
  dbms_output.put_line('T12 student 1001: ' || v_old_gpa || ' -> ' || v_new_gpa);

  pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  dbms_output.put_line('T13 student 1010: ' || v_old_gpa || ' -> ' || v_new_gpa);

  -- step 5: report
  dbms_output.put_line('--- Step 5: report ---');
  pr_course_report('Computer Science');

  -- step 6: verification (T14)
  dbms_output.put_line('--- Step 6: log rows per action for this run ---');
  for lg in (select action, count(*) as total
             from registrar_log
             where log_id > v_start_log_id
             group by action
             order by action) loop
    dbms_output.put_line(lg.action || ': ' || lg.total);
  end loop;

  dbms_output.put_line('--- Step 6: status of the functions and procedures ---');
  for obj in (select object_name, object_type, status
              from user_objects
              where object_type in ('FUNCTION', 'PROCEDURE')
              and (object_name like 'FN\_%' escape '\'
                   or object_name like 'PR\_%' escape '\')
              order by object_type, object_name) loop
    dbms_output.put_line(obj.object_type || ' ' || obj.object_name || ': ' || obj.status);
    if obj.status <> 'VALID' then
      v_invalid := v_invalid + 1;
    end if;
  end loop;
  dbms_output.put_line('Invalid objects: ' || v_invalid);

  -- step 7: clean up
  rollback;
  dbms_output.put_line('--- Step 7: rolled back ---');
end;
/

-- step 7 check with sql, after the rollback (T15)
select count(*) as enrollment_rows from enrollments;

select count(*) as log_rows from registrar_log;

-- the test conditions are undone too
select status as student_1049_status from students where student_id = 1049;

select max_students as course_115_max_students from courses where course_id = 115;
