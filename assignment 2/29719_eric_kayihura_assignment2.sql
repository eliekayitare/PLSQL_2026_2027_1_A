/* =======================================
   Task A1. Sql recap
   Name: Eric Kayihura  Id: 29719
   =======================================*/
   
   --Task A1.
   
   --(a) Department summary showing employee count, salary matrics, and course counts using left join and correlated subquery
   
   SELECT d.department_name, d.location, count(e.employee_id) as number_of_employees, NVL(SUM(salary), 0) as total_salary_bill,
   ROUND(NVL(AVG(e.salary), 0),2) as average_salary, (SELECT count(*) from courses c where c.department = d.department_name)
   as number_of_courses from departments d left join employees e on e.department = d.department_name group by d.department_name,
   d.location order by total_salary_bill desc;
  
  --(b) Departments exceeding their budget using Group BY and HAVING
  
    SELECT d.department_name, d.budget, SUM(e.salary) as total_salary_bill, (SUM(e.salary)-d.budget) as amount_over_budget
    from departments d inner join employees e on d.department_name = e.department
    GROUP BY d.department_name, d.budget HAVING SUM(e.salary) > d.budget;