-- ============================================================
-- File    : 28478_melissa_assignment2.sql
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Student : Melissa | ID: 28478
-- Date    : October 2026
-- ============================================================

SET SERVEROUTPUT ON


-- ============================================================
-- SECTION A: SQL RECAP (10 pts)
-- ============================================================

-- ===========================================
-- TASK A1(a): Department Summary Query
-- Student: Melissa | ID: 28478
-- ===========================================
-- LEFT JOIN keeps departments with no employees (they show 0).
-- A correlated subquery counts courses separately to avoid a cross-product
-- that would inflate both employee and course counts in the same query.
-- Results ordered by total salary bill descending.

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id)                           AS num_employees,
    NVL(SUM(e.salary), 0)                          AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2)                AS avg_salary,
    (SELECT COUNT(*)
       FROM courses c
      WHERE c.department = d.department_name)       AS num_courses
FROM departments d
    LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: Melissa | ID: 28478
-- ===========================================
-- GROUP BY aggregates salary per department.
-- HAVING keeps only those where the total salary bill exceeds the budget.

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary)            AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
    JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


-- ============================================================
