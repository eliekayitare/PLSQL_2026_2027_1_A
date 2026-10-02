-- ===========================================
-- TASK A1: SQL Recap
-- Student: Arnold Gusenga  ID: 29820

-- SECTION A:
-- (a) LEFT JOIN keeps departments with no employees;
--     correlated subquery counts courses per department.

SELECT d.department_name,d.location,
       COUNT(e.employee_id) AS employees,
       NVL(SUM(e.salary), 0) AS total_salary,
       NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
       (SELECT COUNT(*)
         FROM courses c
         WHERE c.department = d.department_name) AS courses
FROM departments d
    LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary DESC

-- I started with DEPARTMENTS and used a LEFT JOIN to EMPLOYEES 
-- so every department appears, even those with no staff, using
-- COUNT(e.employee_id) and NVL(SUM(e.salary), 0) to avoid counting
-- null rows or showing null totals. 

-- b)This uses GROUP BY and HAVING as required and returns only departments
-- whose total salary bill exceeds their budget.
SELECT department_name,budget,
       SUM(salary) AS total_salary_bill,
       SUM(salary) - budget AS over_budget
FROM departments d
JOIN employees e
  ON e.department = d.department_name
GROUP BY department_name, budget
HAVING SUM(salary) > budget;