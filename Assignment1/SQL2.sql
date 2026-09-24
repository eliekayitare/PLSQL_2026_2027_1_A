select count (*) as total_students , course_id from enrollments group by course_id having count(*)>=5 ;

select e.first_name, d.department_name ,d.budget from employees e
inner join departments d on e.department = d.department_name;
select count(*) as total_students ,e.course_id,c.course_name from enrollments e inner join courses c 
on e.course_id =c.course_id 
group by e.course_id ,c.course_name;
select first_name , salary from employees where salary >( select avg(salary) from employees where department='Business');
select count (*) as total_students, course_id from enrollments group by course_id having count(*)>( select avg(count(*))as avg_students from enrollments group by course_id);

set serveroutput on
declare
NAMES varchar2(50):='HI PLSQL GROUP A';
BEGIN
dbms_output.put_line('MY NAMES IS:'|| NAMES);
end;
/
set serveroutput on;
declare 
num1 number := 10;
num2 number := 5;
begin
dbms_output.put_line('ADD:'|| (num1+num2));
dbms_output.put_line('SUB:'|| (num1-num2));
dbms_output.put_line('MULT:'|| (num1*num2));
dbms_output.put_line('DIV:'|| (num1/num2));
end;
num1 number prompt 'enter the first number';
num2 number prompt 'enter the second number';
names char prompt 'Enter your names';
declare
v_num1 number :=&num1;
v_num2 number :=&num2;
v_names number :=&num1;
begin 
dbms_output.put_line(v_num1);
dbms_output.put_line(v_num2);
end;
/

declare
v_emp_id number:=2;
v_first_name varchar2(50);
v_last_name varchar2(50);
v_salary number ;
begin 
select first_name,last_name,salary into v_first_name,v_last_name,v_salary  from employees where employee_id=v_emp_id;
dbms_output.put_line(v_first_name);
dbms_output.put_line(v_last_name);
dbms_output.put_line(v_salary);
exception
when no_data_found then
dbms_output.put_line('no employee found here');
end;
/
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;