-- ===========================================
-- TASK A: SQL Recap
-- Student: MUTANGANA Joseph | ID: 29061
-- ===========================================

-- Firstly, in this task, I have used different sql commands and functions combined together to acomplish the task.
--For example, to get summaation salary I used sum() with nvl() to replace null values by 0, I also used count to show me the number of items.
--Secondary, I also used Group by clause to make grouped result.
--Morever, I used the having clause to filter the groups.
--Then, correlted subqueries used to exapand logic so results comes accurately.

--A1 a:

select d.department_name, d.location, nvl(count(e.employee_id),0) as number_of_employees,
nvl(sum(e.salary),0) as total_salary_bill,
round(nvl(avg(e.salary),0), 2) as average_salary, (select nvl(count(c.course_id),0)  from courses c where c.department = d.department_name) as total_courses
from departments d
left join
employees e on e.department = d.department_name
group by d.department_name, d.location
order by nvl(sum(e.salary),0) desc ;


--A1 b:
select d.department_name, d.budget, (select sum(e.salary) from employees e where e.department = d.department_name) as total_salary_bill,
(select sum(e.salary) from employees e where e.department = d.department_name)- d.budget as Amount_over_budget
from departments d
group by d.department_name, d.budget
having (select sum(e.salary) from employees e where e.department = d.department_name) > d.budget ;



-- ===========================================
-- TASK B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPU
-- Student: MUTANGANA Joseph | ID: 29061
-- ===========================================


--B1
set SERVEROUTPUT on

declare 
v_c_name varchar2(100) :='PL/SQL Programming';
v_cr number(1) :=3;
v_date date :=date'2024-09-01';
is_heavy boolean :=TRUE;
v_check varchar2(5);

begin
dbms_output.put_line('Course: '||v_c_name);
dbms_output.put_line('Credits: '||v_cr);
dbms_output.put_line('Semester Start: '||v_date);

if v_cr >=3 then
is_heavy := TRUE;
v_check :='TRUE';
else
is_heavy := FALSE;
v_check :='FALSE';
end if;
dbms_output.put_line('Heavy Course: ' || v_check);

end;
/


--B2
set SERVEROUTPUT on

declare 
v_course_id number :=110;
v_course_name courses.course_name%TYPE;
v_cr courses.credits%TYPE;
v_instructor courses.instructor%TYPE;
v_max courses.max_students%TYPE;

begin
select course_name,credits, instructor, max_students into
 v_course_name,v_cr, v_instructor, v_max
from courses where course_id = v_course_id;

dbms_output.put_line('Course Name: '||v_course_name);
dbms_output.put_line('Credits: '||v_cr);
dbms_output.put_line('Instructor: '||v_instructor);
dbms_output.put_line('Max_students: '||v_max);
if v_max <=25 then
dbms_output.put_line('Limited seats available!');
end if;
end;
/

-- B3
set SERVEROUTPUT on

declare 
v_employee employees%ROWTYPE;
v_hire_year     NUMBER;
v_years_worked  NUMBER;

begin
select *  into v_employee from employees where employee_id = 22;
v_hire_year := extract(year from v_employee.hire_date);
v_years_worked := trunc(months_between(sysdate, v_employee.hire_date) / 12);
dbms_output.put_line('Full Name: '||v_employee.first_name || ' ' || v_employee.last_name);
dbms_output.put_line('Department: '||v_employee.department);
dbms_output.put_line('Salary: '||v_employee.salary);
dbms_output.put_line('Hire Year: '||v_hire_year);
dbms_output.put_line('Years Worked: '||v_years_worked);
end;
/