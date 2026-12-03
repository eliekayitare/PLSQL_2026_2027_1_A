-- ===========================================
-- TASK C2: Explicit Cursor Attributes (%ISOPEN, %ROWCOUNT)
-- name: Umutoniwase Justine | ID: 28782
-- ===========================================

declare
  cursor c_salaries is
    select employee_id,
           first_name || ' ' || last_name as full_name,
           job_title,
           salary
    from employees
    order by salary desc nulls last;

  r_employee c_salaries%rowtype;
begin
 
  if c_salaries%isopen then
    dbms_output.put_line('Before OPEN: cursor is OPEN');
  else
    dbms_output.put_line('Before OPEN: cursor is CLOSED');
  end if;

  open c_salaries;

 
  if c_salaries%isopen then
    dbms_output.put_line('After OPEN : cursor is OPEN');
  else
    dbms_output.put_line('After OPEN : cursor is CLOSED');
  end if;

  dbms_output.put_line('TOP 5 EARNERS');
  loop
    fetch c_salaries into r_employee;
    exit when c_salaries%notfound;

   
        dbms_output.put_line(c_salaries%rowcount || '. ' || r_employee.full_name
                         || ' | ' || r_employee.job_title
                         || ' | ' || r_employee.salary);
    
    exit when c_salaries%rowcount = 5;
  end loop;


  dbms_output.put_line('%ROWCOUNT after the loop: ' || c_salaries%rowcount);

  close c_salaries;

 
  if c_salaries%isopen then
    dbms_output.put_line('After CLOSE: cursor is OPEN');
  else
    dbms_output.put_line('After CLOSE: cursor is CLOSED');
  end if;
exception
  when others then
    if c_salaries%isopen then
      close c_salaries;
    end if;
    dbms_output.put_line('Error: ' || sqlerrm);
end;
/
