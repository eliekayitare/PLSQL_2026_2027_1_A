-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1: SQL Mastery
-- Student: Kelly TUYISENGE (ID 28417)
-- Branch: 28417_kelly_tuyisenge_assignment1
-- Schema: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS
-- ============================================================

-- ------------------------------------------------------------
-- SECTION A: Filtering, Sorting, and Expressions
-- ------------------------------------------------------------

-- A1: List the first name, last name and email of all students with a
-- GPA of 3.5 or higher. WHERE gpa >= 3.5 keeps only those students
-- (>= so a GPA of exactly 3.5 is included) and ORDER BY gpa DESC sorts
-- from the highest GPA to the lowest.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: List the Computer Science courses that carry 4 credits, showing
-- the course name, course code and instructor. The WHERE clause has two
-- conditions joined by AND, so a course must be in the Computer Science
-- department and also have exactly 4 credits to appear in the result.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' AND credits = 4;

-- A3: Report every student's name with a new column called standing.
-- CASE checks the conditions from top to bottom and returns the first
-- match: GPA of 3.7 or more is 'Honors', GPA of 3.0 or more (and so
-- below 3.7) is 'Good', and everything else is 'Probation'.
-- The || operator joins first and last name into one column.
SELECT first_name || ' ' || last_name AS student_name,
       CASE
         WHEN gpa >= 3.7 THEN 'Honors'
         WHEN gpa >= 3.0 THEN 'Good'
         ELSE 'Probation'
       END AS standing
FROM students;

-- A4: List students whose email domain is email.com and who enrolled on
-- or after 1 January 2024, using enrollment_date from the STUDENTS table.
-- LIKE '%@email.com' matches any address ending in @email.com, and the
-- DATE literal is compared with >=. Results are sorted by enrollment date.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- ------------------------------------------------------------
-- SECTION B: Aggregation and Grouping
-- ------------------------------------------------------------

-- B1: For each department, show the department name and the average
-- salary of its employees, rounded to 2 decimal places. GROUP BY puts
-- the employees into one group per department, AVG(salary) calculates
-- each group's average, ROUND(..., 2) trims it to 2 decimals, and
-- ORDER BY avg_salary DESC lists the best-paid department first.
SELECT department AS department_name,
       ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;