-- Section E

-- ===========================================
-- TASK E1: One cursor variable, three reports
-- Student 1: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- Student 2: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- to test the 4 cases change v_report to HONOURS, PROBATION, NEW_INTAKE and something else
declare
  v_cur    sys_refcursor;
  v_report varchar2(20) := 'HONOURS';
  v_id     students.student_id%type;
  v_name   varchar2(120);
  v_gpa    students.gpa%type;
  v_date   students.enrollment_date%type;
begin
  -- open the same cursor variable for a different query each time
  if v_report = 'HONOURS' then
    open v_cur for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students
      where gpa >= 3.7
      order by gpa desc;
  elsif v_report = 'PROBATION' then
    open v_cur for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students
      where gpa < 3.0
      order by gpa asc;
  elsif v_report = 'NEW_INTAKE' then
    open v_cur for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students
      where enrollment_date >= date '2024-09-01'
      order by enrollment_date desc;
  else
    dbms_output.put_line('Unknown report type');
  end if;

  -- only fetch if a cursor was opened
  if v_cur%isopen then
    -- one common loop for all the reports
    loop
      fetch v_cur into v_id, v_name, v_gpa, v_date;
      exit when v_cur%notfound;
      dbms_output.put_line(v_id || ' | ' || v_name || ' | GPA ' || to_char(v_gpa, 'FM0.0') ||
                           ' | ' || to_char(v_date, 'YYYY-MM-DD'));
    end loop;
    dbms_output.put_line('Rows: ' || v_cur%rowcount);
    close v_cur;
  end if;
exception
  when others then
    if v_cur%isopen then
      close v_cur;
    end if;
    dbms_output.put_line('Error: ' || sqlerrm);
end;
/
