-- ============================================================
-- Database Development with PL/SQL - Assignment 2
-- PL/SQL Fundamentals (Variables, Conditions and Loops)
-- Student Name: Cedrick Rukundo | ID: 27946
-- ============================================================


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

