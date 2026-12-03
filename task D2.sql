-- ===========================================
-- TASK D2: Nested Cursors with Two Parameters - Staff Above Department Average
-- Student: Umutoniwase Justine | ID: 28782
-- ===========================================

declare
  cursor c_departments is
    select department_id, department_name
    from departments
    order by department_id;

  cursor c_staff (p_department  employees.department%type,
                  p_min_salary  employees.salary%type) is
    select first_name || ' ' || last_name as full_name,
           job_title,
           salary
    from employees
    where department = p_department
      and salary > p_min_salary
    order by salary desc;

  v_avg_salary   employees.salary%type;
  v_staff_count  number;
  v_dept_listed  number;
  v_total_listed number := 0;
begin
  for r_dept in c_departments loop
    dbms_output.put_line('==== ' || r_dept.department_name || ' ====');

 
    select avg(salary), count(*)
    into v_avg_salary, v_staff_count
    from employees
    where department = r_dept.department_name;

    if v_staff_count = 0 then
      dbms_output.put_line('  No staff in this department');
    else
      dbms_output.put_line('  Average salary: ' || to_char(v_avg_salary, 'fm999,999,990.00'));
      v_dept_listed := 0;

      for r_emp in c_staff(r_dept.department_name, v_avg_salary) loop
        v_dept_listed := v_dept_listed + 1;
        dbms_output.put_line('  ' || r_emp.full_name || ' | ' || r_emp.job_title
                             || ' | Salary: ' || to_char(r_emp.salary, 'fm999,999,990')
                             || ' | Above average by: ' || to_char(r_emp.salary - v_avg_salary, 'fm999,999,990.00'));
      end loop;

      if v_dept_listed = 0 then
        dbms_output.put_line('  No employee earns more than the department average');
      end if;

      v_total_listed := v_total_listed + v_dept_listed;
    end if;

    dbms_output.put_line('');
  end loop;

  dbms_output.put_line('Total employees listed across all departments: ' || v_total_listed);
end;
/
