set SERVEROUTPUT on;


declare
    cursor employee_cursor(dep_name varchar2) is
        select *from employees where department = dep_name;
begin
    dbms_output.put_line('Employees in Computer Science');
    dbms_output.put_line('------------------------------');

    for employee in employee_cursor('Computer Science') loop
         dbms_output.put_line(employee.first_name);
         dbms_output.put_line(employee.last_name);
    end loop;


     dbms_output.put_line('Employees in Business');
     dbms_output.put_line('------------------------------');

    for employee in employee_cursor('Business') loop
         dbms_output.put_line(employee.first_name);
         dbms_output.put_line(employee.last_name);
    end loop;


     dbms_output.put_line('Employees in Engineering');
     dbms_output.put_line('------------------------------');

    for employee in employee_cursor('Engineering') loop
         dbms_output.put_line(employee.first_name);
         dbms_output.put_line(employee.last_name);
    end loop;

end;
/

