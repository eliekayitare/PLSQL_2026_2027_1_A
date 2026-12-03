-- ===========================================
-- TASK E1: Cursor Variable (SYS_REFCURSOR) - One Cursor, Three Reports
-- Student: Umutoniwase Justine | ID: 28782
-- ===========================================

declare
  v_cursor          sys_refcursor;
  v_report          varchar2(20) := upper(trim('&report_type'));
  v_student_id      students.student_id%type;
 
  v_full_name       varchar2(101);
  v_gpa             students.gpa%type;
  v_enrollment_date students.enrollment_date%type;
begin
  if v_report = 'HONOURS' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students
      where gpa >= 3.7
      order by gpa desc, student_id;
  elsif v_report = 'PROBATION' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students
      where gpa < 3.0
      order by gpa asc, student_id;
  elsif v_report = 'NEW_INTAKE' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students
      where enrollment_date >= date '2024-09-01'
      order by enrollment_date desc, student_id;
  else
   
    dbms_output.put_line('Unknown report type');
  end if;

 
  if v_cursor%isopen then
    dbms_output.put_line('REPORT: ' || v_report);
    dbms_output.put_line('----------------------------------------------------------------');
    loop
      fetch v_cursor into v_student_id, v_full_name, v_gpa, v_enrollment_date;
      exit when v_cursor%notfound;
      dbms_output.put_line(v_student_id || ' | ' || v_full_name
                           || ' | GPA ' || to_char(v_gpa, 'fm0.0#')
                           || ' | Enrolled ' || to_char(v_enrollment_date, 'DD-MON-YYYY'));
    end loop;
    dbms_output.put_line('----------------------------------------------------------------');
    dbms_output.put_line('Rows returned: ' || v_cursor%rowcount);
    close v_cursor;
  end if;
exception
  when others then
    if v_cursor%isopen then
      close v_cursor;
    end if;
    dbms_output.put_line('Error: ' || sqlerrm);
end;
/