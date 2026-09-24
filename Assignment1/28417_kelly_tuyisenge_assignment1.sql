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

-- B2: Show each course's name and how many students are enrolled in it,
-- including courses with zero enrollments. A LEFT JOIN keeps every
-- course even when it has no matching row in ENROLLMENTS, and
-- COUNT(e.enrollment_id) counts only real enrollment rows, so a course
-- with none shows 0 (COUNT(*) would wrongly show 1). Results are sorted
-- by the count, highest first, and by course name to settle ties.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC, c.course_name;

-- B3: List only the courses that have more than 5 enrollments. The rows
-- are grouped by course and counted, then HAVING keeps only the groups
-- whose count is above 5. HAVING is used instead of WHERE because WHERE
-- runs before the grouping, when the counts do not exist yet. Oracle
-- does not allow the alias in HAVING, so the COUNT is written out again.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC, c.course_name;

-- B4: For each student, show the full name and the average score across
-- their enrollments, rounded to 1 decimal place, only for students with
-- at least one non-NULL score. WHERE e.score IS NOT NULL throws away the
-- enrollments that have no score yet, so a student with no scores at all
-- does not appear, and AVG then works out the average per student.
-- (= NULL never works in SQL, so IS NOT NULL is used for the test.)
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY student_name;

-- B5: Find the highest, lowest and average GPA across all students in
-- one query, each in its own labeled column. MAX, MIN and AVG each read
-- the whole gpa column and return one value. There is no GROUP BY, so
-- the entire table is treated as a single group and one row comes back.
-- The average is rounded to 2 decimals to match the precision of GPA.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- ------------------------------------------------------------
-- SECTION C: Joins
-- ------------------------------------------------------------

-- C1: List every enrollment as the student's full name, the course name
-- and the grade, using an inner join across the three tables.
-- ENROLLMENTS only stores student and course ID numbers, so it is joined
-- to STUDENTS on student_id and to COURSES on course_id to fetch the
-- names. An inner join keeps a row only when a match exists in all three
-- tables. Enrollments without a grade yet still appear, with a NULL grade.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c ON c.course_id = e.course_id
ORDER BY student_name, c.course_name;

-- C2: List every course together with the budget of the department that
-- offers it. COURSES and DEPARTMENTS share no ID column, so they are
-- matched on the department name (d.department_name = c.department).
-- A LEFT JOIN keeps every course even when no department matches, in
-- which case the budget is shown as NULL instead of the course vanishing.
SELECT c.course_name,
       d.budget AS department_budget
FROM courses c
LEFT JOIN departments d ON d.department_name = c.department
ORDER BY c.course_name;

-- C3: List every employee's name next to their manager's name, using a
-- self-join. EMPLOYEES is used twice under two aliases: e is the employee
-- and m is that employee's manager, linked by m.employee_id = e.manager_id.
-- A LEFT JOIN keeps employees who have no manager, and CASE shows the text
-- 'No Manager' for them. CASE is used instead of NVL because joining two
-- NULL names with ' ' gives a single space in Oracle, not NULL, so NVL
-- would never replace it.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE
         WHEN m.employee_id IS NULL THEN 'No Manager'
         ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM employees e
LEFT JOIN employees m ON m.employee_id = e.manager_id
ORDER BY e.employee_id;

-- C4: List all students who have no enrollments at all, using a join and
-- no subquery. A LEFT JOIN keeps every student, and a student with no
-- matching enrollment gets NULL in all the enrollment columns. The WHERE
-- clause then keeps only those students by testing the primary key,
-- e.enrollment_id IS NULL (a column like grade can be NULL on a real
-- enrollment, so it would give wrong results). With the current data every
-- student is enrolled, so this query correctly returns no rows.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
WHERE e.enrollment_id IS NULL
ORDER BY s.student_id;

-- C5: List every department with its manager's name and the number of
-- employees in it, one row per department. DEPARTMENTS is joined to
-- EMPLOYEES twice: m is the manager, matched on the ID
-- (m.employee_id = d.manager_id), and e are the department's employees,
-- matched on the department name. Both are LEFT JOINs so a department with
-- no manager or no employees (English) still appears. COUNT(e.employee_id)
-- counts only real employee rows, so English shows 0. GROUP BY collapses
-- the employees into one row per department. The manager text 'No Manager'
-- for a missing manager is my own choice, matching C3.
SELECT d.department_name,
       CASE
         WHEN m.employee_id IS NULL THEN 'No Manager'
         ELSE m.first_name || ' ' || m.last_name
       END AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON m.employee_id = d.manager_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name,
         m.employee_id, m.first_name, m.last_name
ORDER BY d.department_id;

-- ------------------------------------------------------------
-- SECTION D: Subqueries
-- ------------------------------------------------------------

-- D1: List the names of students enrolled in PL/SQL Programming (course
-- code CS202), using subqueries and no join. The innermost query finds
-- the course_id from the course code, so no ID is hardcoded (course_code
-- is unique, so it returns exactly one value and = is safe). The middle
-- query returns the IDs of all students enrolled in that course, and the
-- outer query keeps only the students whose student_id is IN that list.
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (SELECT student_id
                     FROM enrollments
                     WHERE course_id = (SELECT course_id
                                        FROM courses
                                        WHERE course_code = 'CS202'))
ORDER BY student_name;

-- D2: List every course whose average enrollment score is above the
-- overall average score across all enrollments, using a correlated
-- subquery. The first subquery is correlated: it refers to c.course_id
-- from the outer query, so it is re-run for each course and returns that
-- one course's average score. The second subquery has no link to the
-- outer query and returns a single overall average. AVG ignores NULL
-- scores, so enrollments that have not been scored yet do not count as 0.
SELECT c.course_name
FROM courses c
WHERE (SELECT AVG(e.score)
       FROM enrollments e
       WHERE e.course_id = c.course_id)
      > (SELECT AVG(score) FROM enrollments)
ORDER BY c.course_name;

-- D3: Find the employee(s) with the highest salary in their own
-- department, using a correlated subquery. EMPLOYEES is used twice: e is
-- the employee being checked and e2 ranges over all employees. The inner
-- query refers to e.department, so it is re-run for each employee and
-- returns the maximum salary of that employee's own department. The
-- employee is kept only when their salary equals that maximum, and = also
-- keeps everyone who ties for the top. The task lists no columns, so I
-- show the name, department and salary.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (SELECT MAX(e2.salary)
                  FROM employees e2
                  WHERE e2.department = e.department)
ORDER BY e.department;

-- D4: List the names of courses that have never had a single enrollment,
-- using IN with a subquery (NOT IN, the opposite test). The subquery
-- returns every course_id that appears in ENROLLMENTS, and the outer query
-- keeps a course only when its course_id is NOT IN that list. The
-- condition course_id IS NOT NULL inside the subquery is a safety guard:
-- if the list contained a single NULL, NOT IN would return no rows at
-- all. With the current data every course has enrollments, so this query
-- correctly returns no rows.
SELECT course_name
FROM courses
WHERE course_id NOT IN (SELECT course_id
                        FROM enrollments
                        WHERE course_id IS NOT NULL)
ORDER BY course_name;

-- ------------------------------------------------------------
-- SECTION E: Data Definition & Manipulation
-- ------------------------------------------------------------

-- E1: Add a new column advisor_id to STUDENTS, referencing
-- employees(employee_id), so each student can optionally be linked to
-- an employee as their advisor. No NOT NULL is added, so existing
-- students default to no advisor (NULL) until one is assigned.
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: Raise the salary of every employee in the Engineering department
-- by 5%. Multiplying by 1.05 adds 5% on top of the current salary. The
-- WHERE clause is essential here, since an UPDATE with no WHERE changes
-- every row in the table.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3: Remove all enrollments with status 'Active', a grade of 'C', and a
-- score below 73. Before deleting, the SELECT below uses the exact same
-- WHERE clause to show which rows will be affected, so the DELETE never
-- runs blind. When run, the SELECT matched 5 rows, and the DELETE removed
-- exactly those 5, confirmed by enrollments dropping from 75 to 70 rows
-- (checked afterward with SELECT COUNT(*) FROM enrollments).
SELECT enrollment_id, student_id, course_id, grade, score, status
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4: Create a view called honor_roll showing the full name, GPA and
-- enrollment date of every student with a GPA of 3.7 or above, ordered
-- by GPA descending. A view stores the query itself, not the data, so
-- it re-runs the SELECT each time it is queried. The check query below
-- confirmed the view returns the expected 17 'Honors' students from A3.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT * FROM honor_roll;

-- ------------------------------------------------------------
-- SECTION F: Bonus
-- ------------------------------------------------------------

-- F1 (Bonus): Rank students by GPA within their own enrollment cohort,
-- where a cohort is every student sharing the same enrollment_date.
-- PARTITION BY enrollment_date restarts the ranking for each cohort,
-- and ORDER BY gpa DESC ranks the highest GPA as 1 within that cohort.
-- RANK() is used so tied GPAs share the same rank and the next rank
-- skips accordingly (e.g. two students tied at rank 1 means the next
-- student is rank 3, not 2).
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;