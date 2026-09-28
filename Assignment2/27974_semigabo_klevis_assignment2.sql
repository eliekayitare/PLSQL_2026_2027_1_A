--===================================
-- ASSIGNMENT 2 PL/SQL
-- SEMIGABO IRAKOZE KLEVIS ID 27974
--==================================


--=================================
--SECTION A:
--================================
--A1
/* I used a normal  sql query and COUNT function as usual but we then used NVL which handles NULL values and takes two 
arguments: the value then the placeholder in case the values becomes a NULL value. The best correlated query had 
to be used in select instead of JOining courses with departments table */
SELECT 
d.department_name,
d.location,
COUNT(e.employee_id)                 AS num_employees,
NVL(SUM(e.salary), 0)                AS total_salary_bill,
NVL(ROUND(AVG(e.salary), 2), 0)      AS avg_salary,
(SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS number_of_courses
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP  BY d.department_name, d.location
ORDER  BY total_salary_bill DESC;
