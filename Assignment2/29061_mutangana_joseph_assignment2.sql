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