-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student: Umutoniwase Justine | ID: 28782
-- ===========================================

set serveroutput on

declare
  cursor c_cohort is
    select student_id,
           first_name || ' ' || last_name as full_name,
           email,
           gpa
    from students
    where enrollment_date = date '2024-09-01'
    order by gpa desc;

  r_student   c_cohort%rowtype;
  v_count     number := 0;
  v_total_gpa number := 0;
  v_gpa_count number := 0;
begin
  dbms_output.put_line('STUDENTS IN THE 2024-09-01 COHORT');
  dbms_output.put_line('----------------------------------------------------------------');

  open c_cohort;
  loop
    fetch c_cohort into r_student;
    
    exit when c_cohort%notfound;

    v_count := v_count + 1;

    if r_student.gpa is not null then
      v_total_gpa := v_total_gpa + r_student.gpa;
      v_gpa_count := v_gpa_count + 1;
    end if;

    dbms_output.put_line(v_count || '. ' || r_student.full_name
                         || ' (' || r_student.student_id || ') | '
                         || r_student.email
                         || ' | GPA ' || to_char(r_student.gpa, 'fm0.0'));
  end loop;
  close c_cohort;

  dbms_output.put_line('----------------------------------------------------------------');
  dbms_output.put_line('Total students: ' || v_count);
  if v_gpa_count > 0 then
    dbms_output.put_line('Cohort average GPA: ' || to_char(round(v_total_gpa / v_gpa_count, 2), 'fm0.00'));
  else
    dbms_output.put_line('Cohort average GPA: not available');
  end if;
exception
  when others then

    if c_cohort%isopen then
      close c_cohort;
    end if;
    dbms_output.put_line('Error: ' || sqlerrm);
end;
/