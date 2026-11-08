set serveroutput on

declare
  v_msg    varchar2(200);
  v_enr_id enrollments.enrollment_id%type;
  v_old    students.gpa%type;
  v_new    students.gpa%type;
begin
  -- step 1: test conditions
  update students set status = 'Suspended' where student_id = 1049;
  update courses  set max_students = 3     where course_id = 115;

  -- step 2: enrollment requests
  for r in (select 'T1' as test_id, 1010 as student_id, 103 as course_id from dual
            union all select 'T2', 1001, 101 from dual
            union all select 'T3', 1016, 110 from dual
            union all select 'T4', 1049, 104 from dual
            union all select 'T5', 1020, 115 from dual
            union all select 'T6', 9999, 101 from dual
            union all select 'T7', 1030, 999 from dual) loop
    pr_enroll_student(r.student_id, r.course_id, v_msg);
    dbms_output.put_line(r.test_id || ' | ' || v_msg);
  end loop;

  -- step 3: scores
  select enrollment_id
    into v_enr_id
    from enrollments
   where student_id = 1010
     and course_id  = 103;

  pr_record_score(v_enr_id, 87.3, v_msg);  dbms_output.put_line('T8  | ' || v_msg);
  pr_record_score(3, 91.2, v_msg);         dbms_output.put_line('T9  | ' || v_msg);
  pr_record_score(5, 105, v_msg);          dbms_output.put_line('T10 | ' || v_msg);
  pr_record_score(9999, 80, v_msg);        dbms_output.put_line('T11 | ' || v_msg);

  -- step 4: gpa
  pr_recalculate_gpa(1001, v_old, v_new);
  dbms_output.put_line('T12 | 1001: ' || to_char(v_old, 'fm0.00') || ' -> ' || to_char(v_new, 'fm0.00'));
  pr_recalculate_gpa(1010, v_old, v_new);
  dbms_output.put_line('T13 | 1010: ' || to_char(v_old, 'fm0.00') || ' -> ' || to_char(v_new, 'fm0.00'));

  -- step 5: report
  pr_course_report('Computer Science');
end;
/

-- step 6: verification
select action, count(*) as total
from registrar_log
group by action
order by action;

select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;

-- step 7: clean up
rollback;

select count(*) as enrollments_rows from enrollments;
select count(*) as log_rows from registrar_log;
select student_id, status from students where student_id = 1049;
select course_id, max_students from courses where course_id = 115;