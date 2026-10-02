-- QUESTION 1 SECTION A
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
    (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS number_of_courses
    FROM departments d
    LEFT JOIN employees e ON e.department = d.department_name
    GROUP BY
    d.department_name,
    d.location
    ORDER BY
    total_salary_bill DESC;
    
    
-- QUESTION 2 SECTION A

SELECT d.department_name, d.budget, SUM(e.salary) AS total_salary_bill, SUM(e.salary) - d.budget AS over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY over_budget DESC;
