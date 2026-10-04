-- ===========================================
-- TASK A1: SQL Recap
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

-- A1(a): For every department, show name, location, employee count,
-- total salary, average salary (2 dp) and course count. A LEFT JOIN
-- to employees keeps departments with no employees (COUNT/SUM/AVG
-- naturally give 0/NULL for those, NVL forces 0). The course count
-- uses a correlated subquery instead of a second join, because
-- joining both employees and courses directly would multiply rows
-- (e.g. 3 employees x 2 courses = 6 rows for one department),
-- corrupting both counts. Sorted by total salary, highest first.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS employee_count,
       NVL(SUM(e.salary), 0) AS total_salary,
       NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
       (SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name) AS course_count
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.location
ORDER BY total_salary DESC;

-- A1(b): List departments whose total salary bill exceeds their
-- budget, showing the department name, budget, total salary and the
-- amount over budget. Uses a plain JOIN (not LEFT JOIN) since a
-- department with no employees can never be over budget. HAVING
-- filters after the SUM is calculated per group, since WHERE cannot
-- test an aggregate.
SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;