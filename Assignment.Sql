-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1: SQL Mastery
-- =====================================================================
-- NOTE ON COLUMN NAMES: this script assumes the column names implied by
-- the assignment text (student_id, first_name, last_name, email, gpa,
-- enrollment_date for STUDENTS; course_id, course_name, course_code,
-- credits, department, instructor for COURSES; enrollment_id,
-- student_id, course_id, grade, score, status for ENROLLMENTS;
-- employee_id, first_name, last_name, salary, department, manager_id
-- for EMPLOYEES; department_name, budget, manager_id for DEPARTMENTS).
-- Your class install script may spell some of these slightly
-- differently (e.g. dept_name vs department_name) -- run a quick
-- DESCRIBE on each table first and adjust any mismatched column names
-- before you run this.
-- =====================================================================


-- =====================================================================
-- SECTION A: Filtering, Sorting, and Expressions
-- =====================================================================

-- A1: Students with GPA >= 3.5, highest to lowest GPA.
-- Simple WHERE filter + ORDER BY DESC.
SELECT first_name, last_name, email, gpa
FROM   students
WHERE  gpa >= 3.5
ORDER BY gpa DESC;


-- A2: Computer Science courses worth 4 credits.
-- Filter on two columns at once (department + credits).
SELECT course_name, course_code, instructor
FROM   courses
WHERE  department = 'Computer Science'
AND    credits = 4;


-- A3: CASE expression to bucket students into a standing.
-- CASE evaluates top-to-bottom, so order the conditions from
-- most restrictive (Honors) to least restrictive (Probation).
SELECT first_name,
       last_name,
       gpa,
       CASE
           WHEN gpa >= 3.7                 THEN 'Honors'
           WHEN gpa >= 3.0 AND gpa < 3.7   THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM   students
ORDER BY gpa DESC;


-- A4: Students with an email.com address who enrolled on/after 1-Jan-2024.
-- Uses STUDENTS.enrollment_date as instructed (not ENROLLMENTS).
-- LIKE with a wildcard prefix matches any local part before @email.com.
SELECT first_name,
       last_name,
       enrollment_date
FROM   students
WHERE  email LIKE '%@email.com'
AND    enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- =====================================================================
-- SECTION B: Aggregation and Grouping
-- =====================================================================

-- B1: Average salary per department, rounded to 2 decimals, highest first.
-- GROUP BY collapses rows per department; ROUND formats the AVG.
SELECT department,
       ROUND(AVG(salary), 2) AS avg_salary
FROM   employees
GROUP BY department
ORDER BY avg_salary DESC;


-- B2: Enrollment count per course, including courses with zero enrollments.
-- LEFT JOIN keeps every course even when there is no matching
-- ENROLLMENTS row; COUNT on the enrollment id ignores the NULLs that
-- the LEFT JOIN produces for empty courses (COUNT(*) would wrongly
-- count those non-matches as 1).
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


-- B3: Courses with more than 5 enrollments (HAVING filters after grouping).
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
JOIN   enrollments e
       ON e.course_id = c.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;


-- B4: Average score per student, only for students with >=1 scored enrollment.
-- Inner join to ENROLLMENTS automatically drops students with zero
-- enrollments; filtering e.score IS NOT NULL before grouping removes
-- ungraded rows from the average without needing HAVING.
SELECT s.first_name,
       s.last_name,
       ROUND(AVG(e.score), 1) AS avg_score
FROM   students s
JOIN   enrollments e
       ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP BY s.first_name, s.last_name;


-- B5: Highest, lowest, and average GPA across all students in one row.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM   students;


-- =====================================================================
-- SECTION C: Joins
-- =====================================================================

-- C1: Every enrollment as student name, course name, grade (inner join, 3 tables).
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id;


-- C2: Every course with its department's budget.
-- LEFT JOIN so courses survive even if no department row matches
-- (e.g. a typo/legacy department name with no matching budget).
SELECT c.course_name,
       d.budget
FROM   courses c
LEFT JOIN departments d
       ON c.department = d.department_name;


-- C3: Self-join on EMPLOYEES to pair each employee with their manager.
-- LEFT JOIN because employees at the top (no manager_id) must still
-- appear; NVL substitutes 'No Manager' for the NULL that results.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM   employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id;


-- C4: Students with no enrollments at all (JOIN + filter for the missing side).
-- LEFT JOIN students to enrollments, then keep only rows where the
-- enrollment side never matched (e.enrollment_id IS NULL).
SELECT s.first_name, s.last_name
FROM   students s
LEFT JOIN enrollments e
       ON e.student_id = s.student_id
WHERE  e.enrollment_id IS NULL;


-- C5: Each department with its manager's name and employee headcount.
-- Two joins: DEPARTMENTS -> EMPLOYEES (manager) by manager_id/employee_id,
-- and DEPARTMENTS -> EMPLOYEES (staff count) by department name.
-- Aggregating on the manager join and the count join together needs
-- GROUP BY on every non-aggregated column pulled from the manager join.
SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       COUNT(staff.employee_id) AS employee_count
FROM   departments d
LEFT JOIN employees m
       ON d.manager_id = m.employee_id
LEFT JOIN employees staff
       ON staff.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;


-- =====================================================================
-- SECTION D: Subqueries
-- =====================================================================

-- D1: Students enrolled in "PL/SQL Programming" (course code CS202) via subquery.
SELECT first_name, last_name
FROM   students
WHERE  student_id IN (
           SELECT e.student_id
           FROM   enrollments e
           JOIN   courses c ON c.course_id = e.course_id
           WHERE  c.course_code = 'CS202'
       );


-- D2: Courses whose average enrollment score beats the overall average.
-- Correlated subquery re-runs once per COURSES row, comparing that
-- course's average score to the single overall average score.
SELECT c.course_name
FROM   courses c
WHERE  (
           SELECT AVG(e.score)
           FROM   enrollments e
           WHERE  e.course_id = c.course_id
       ) > (
           SELECT AVG(score) FROM enrollments
       );


-- D3: Employee(s) earning the max salary within their own department.
-- Correlated subquery finds MAX(salary) among rows sharing the same
-- department as the outer row, then compares the outer salary to it.
SELECT e.first_name, e.last_name, e.department, e.salary
FROM   employees e
WHERE  e.salary = (
           SELECT MAX(e2.salary)
           FROM   employees e2
           WHERE  e2.department = e.department
       );


-- D4: Courses that have never had a single enrollment (IN with subquery).
SELECT course_name
FROM   courses
WHERE  course_id NOT IN (
           SELECT course_id
           FROM   enrollments
           WHERE  course_id IS NOT NULL
       );
-- NOTE: the inner "WHERE course_id IS NOT NULL" guards against NOT IN
-- silently returning zero rows if ENROLLMENTS.course_id ever contains
-- a NULL -- a NULL in a NOT IN list makes every comparison unknown.


-- =====================================================================
-- SECTION E: Data Definition & Manipulation
-- =====================================================================

-- E1: Add advisor_id to STUDENTS, referencing EMPLOYEES(employee_id).
ALTER TABLE students
ADD advisor_id NUMBER
CONSTRAINT fk_students_advisor REFERENCES employees(employee_id);


-- E2: Give every Engineering employee a 5% raise.
UPDATE employees
SET    salary = salary * 1.05
WHERE  department = 'Engineering';


-- E3a: SELECT to confirm which rows the DELETE below will affect.
-- Run this FIRST and inspect the results before running the DELETE.
SELECT *
FROM   enrollments
WHERE  status = 'Active'
AND    grade = 'C'
AND    score < 73;

-- E3b: Delete those same rows.
DELETE FROM enrollments
WHERE  status = 'Active'
AND    grade = 'C'
AND    score < 73;


-- E4a: Create the honor_roll view.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM   students
WHERE  gpa >= 3.7
ORDER BY gpa DESC;

-- E4b: Check it.
SELECT * FROM honor_roll;


-- =====================================================================
-- SECTION F: Bonus - Window Function
-- =====================================================================

-- F1: Rank students by GPA within their enrollment-date cohort.
-- PARTITION BY resets the ranking for each distinct enrollment_date;
-- DENSE_RANK avoids gaps in the rank sequence when GPAs tie.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       DENSE_RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS cohort_rank
FROM   students
ORDER BY enrollment_date, cohort_rank;
