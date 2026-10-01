-- ============================================================
-- Database Development with PL/SQL - Assignment 2
-- PL/SQL Fundamentals (Variables, Conditions and Loops)
-- Student Name: Cedrick Rukundo | ID: 27946
-- ============================================================

-- I turn this on first, otherwise none of my DBMS_OUTPUT lines show up.
set serveroutput on


-- ===========================================
-- TASK A1(a): Department Overview (plain SQL)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I start from DEPARTMENTS so every department shows up, even English,
-- which has no employees. That is why I use a LEFT JOIN to EMPLOYEES.
-- I count e.employee_id and not *, so a department with nobody gets 0 and not 1.
-- SUM and AVG give NULL for English, so I wrap them in NVL to show 0 instead.
-- For the number of courses I use a correlated subquery instead of joining COURSES.
-- If I joined COURSES too, every employee row would be repeated once per course,
-- and my employee counts and salary totals would come out too big.
select d.department_name,
d.location,
count(e.employee_id) as num_employees,
nvl(sum(e.salary), 0) as total_salary_bill,
nvl(round(avg(e.salary), 2), 0) as avg_salary,
(select count(*)
from courses c
where c.department = d.department_name) as num_courses
from departments d
left join employees e on e.department = d.department_name
group by d.department_id, d.department_name, d.location
order by total_salary_bill desc;


-- ===========================================
-- TASK A1(b): Departments Over Budget (plain SQL)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I group the employees by department to get each total salary bill.
-- The condition is on a total, so it has to go in HAVING, because WHERE runs
-- before the grouping and cannot see SUM().
-- A normal JOIN is enough here: a department with no employees has no salary bill,
-- so it can never be over budget anyway.
-- budget is in the SELECT and in HAVING, so it also has to be in GROUP BY.
select d.department_name,
d.budget,
sum(e.salary) as total_salary_bill,
sum(e.salary) - d.budget as amount_over_budget
from departments d
join employees e on e.department = d.department_name
group by d.department_name, d.budget
having sum(e.salary) > d.budget;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I declare the four variables with the exact types the task asks for.
-- The course name and credits come straight from the COURSES table (course CS201),
-- and the date is set with a date literal when I declare it.
-- The boolean is TRUE when the credits are 3 or more.
-- DBMS_OUTPUT cannot print a boolean, so I use an IF to print it as text.
declare
v_course_name varchar2(100);
v_credits     number(1);
v_sem_start   date := date '2024-09-01';
v_heavy       boolean;
begin
select course_name, credits
into v_course_name, v_credits
from courses
where course_code = 'CS201';

-- the comparison itself gives TRUE or FALSE, so I store it directly
v_heavy := (v_credits >= 3);

dbms_output.put_line('Course: ' || v_course_name);
dbms_output.put_line('Credits: ' || v_credits);
dbms_output.put_line('Semester Start: ' || to_char(v_sem_start, 'DD-MON-YY'));

if v_heavy then
dbms_output.put_line('Heavy Course: TRUE');
else dbms_output.put_line('Heavy Course: FALSE');
end if;
end;
/


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- All four variables use %TYPE, so they always match the real column types
-- and I don't have to guess the sizes.
-- SELECT INTO puts the values of course 110 (Machine Learning) into my variables.
-- If the course has 25 seats or fewer, I print an extra warning line.
-- The exception is there in case the course ID does not exist.
declare
v_name    courses.course_name%type;
v_instr   courses.instructor%type;
v_credits courses.credits%type;
v_max     courses.max_students%type;
begin
select course_name, instructor, credits, max_students
into v_name, v_instr, v_credits, v_max
from courses
where course_id = 110;

dbms_output.put_line('Course: ' || v_name);
dbms_output.put_line('Instructor: ' || v_instr);
dbms_output.put_line('Credits: ' || v_credits);
dbms_output.put_line('Max Students: ' || v_max);

if v_max <= 25 then
dbms_output.put_line('Limited seats available!');
end if;
exception
when no_data_found then
dbms_output.put_line('No course found with that ID');
end;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- v_emp is declared as employees%ROWTYPE, so it can hold a whole employee row.
-- SELECT * INTO fills it with employee 22 (Amy), and I read each field with a dot,
-- like v_emp.salary.
-- EXTRACT gives me just the year she was hired.
-- For complete years of service I divide the months by 12 and use TRUNC,
-- so a year she has not finished yet is not counted.
declare
v_emp   employees%rowtype;
v_years number;
begin
select *
into v_emp
from employees
where employee_id = 22;

v_years := trunc(months_between(sysdate, v_emp.hire_date) / 12);

dbms_output.put_line('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
dbms_output.put_line('Department: ' || v_emp.department);
dbms_output.put_line('Salary: ' || v_emp.salary);
dbms_output.put_line('Hire Year: ' || extract(year from v_emp.hire_date));
dbms_output.put_line('Years of Service: ' || v_years);
exception
when no_data_found then
dbms_output.put_line('No employee found with that ID');
end;
/