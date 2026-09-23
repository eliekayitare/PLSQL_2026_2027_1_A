-- ============================================================
-- INSY 8311 Database Development with PL/SQL - Assignment 1
-- Student: Cedrick Rukundo | Student ID: 27946
-- Schema: lecturer (pluggable database XEPDB1)
-- ============================================================

-- ==================== SECTION A: FILTERING, SORTING, EXPRESSIONS ====================

-- A1: Selects first name, last name and email from STUDENTS.
-- WHERE keeps only students with a GPA of 3.5 or higher.
-- ORDER BY gpa DESC sorts from the highest GPA to the lowest.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Selects course name, code and instructor from COURSES.
-- The two WHERE conditions (joined with AND) keep only Computer Science courses that carry 4 credits.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;

-- A3: Builds a full name with the || operator and uses a CASE expression to create the 'standing' column.
-- CASE checks the conditions in order: GPA >= 3.7 is 'Honors', GPA >= 3.0 (up to 3.69) is 'Good',
-- and everything else (below 3.0) falls to ELSE and is 'Probation'.
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       CASE
         WHEN gpa >= 3.7 THEN 'Honors'
         WHEN gpa >= 3.0 THEN 'Good'
         ELSE 'Probation'
       END AS standing
FROM students;

-- A4: Lists students whose email ends with @email.com and who enrolled on or after 1 January 2024.
-- LIKE '%@email.com' matches any email with that exact domain.
-- DATE '2024-01-01' is an Oracle date literal. The date comes from STUDENTS.enrollment_date, as required.
-- ORDER BY sorts by enrollment date, oldest first.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- ==================== SECTION B: AGGREGATION AND GROUPING ====================

-- B1: Groups employees by department and calculates the average salary with AVG().
-- ROUND(..., 2) rounds the average to 2 decimal places.
-- ORDER BY average_salary DESC shows the highest-paying department first.
SELECT department AS department_name,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- B2: LEFT JOIN keeps every course, even one with no enrollments (its count would be 0).
-- COUNT(e.enrollment_id) counts only real enrollment rows, so a course with no match gets 0.
-- GROUP BY gives one row per course, and ORDER BY sorts by the count from highest to lowest.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: Same grouping as B2, but HAVING filters the groups after counting.
-- Only courses with more than 5 enrollments are kept. (WHERE cannot be used here, because it runs before grouping.)
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- B4: Joins students to their enrollments and groups by student.
-- WHERE e.score IS NOT NULL removes enrollments that have no score yet, so every student shown has at least one score.
-- AVG(e.score) is rounded to 1 decimal place with ROUND(..., 1).
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY average_score DESC;

-- B5: MAX(), MIN() and AVG() all work on the whole STUDENTS table in one query,
-- and each result gets its own labeled column. The average is rounded to 2 decimal places.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- ==================== SECTION C: JOINS ====================

-- C1: INNER JOIN across the three tables: STUDENTS -> ENROLLMENTS -> COURSES.
-- Only rows that match in all three tables are returned.
-- The student's full name is built with ||, and ORDER BY makes the output easy to read.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
JOIN courses c ON e.course_id = c.course_id
ORDER BY s.student_id, c.course_id;

-- C2: LEFT JOIN from COURSES to DEPARTMENTS, matching courses.department to departments.department_name.
-- LEFT JOIN keeps every course, even if no department matches (the budget would then be NULL).
SELECT c.course_name,
       c.department,
       d.budget AS department_budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name
ORDER BY c.course_id;

-- C3: Self-join on EMPLOYEES. The table is used twice: e is the employee and m is that employee's manager.
-- LEFT JOIN keeps employees who have no manager (manager_id is NULL).
-- NVL2 returns the manager's full name when a manager exists, otherwise the text 'No Manager'.
-- (NVL on the joined name would not work, because NULL || ' ' || NULL gives a space, not NULL.)
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL2(m.employee_id, m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id
ORDER BY e.employee_id;

-- C4: Finds students with no enrollments without using a subquery.
-- LEFT JOIN keeps every student. For a student with no enrollment, all ENROLLMENTS columns are NULL,
-- so WHERE e.enrollment_id IS NULL keeps only those students.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

-- C5: One row per department with its manager's name and its number of employees.
-- The first LEFT JOIN (m) links DEPARTMENTS.manager_id to EMPLOYEES.employee_id to get the manager.
-- The second LEFT JOIN (e) links employees to the department by name, so COUNT(e.employee_id) counts them.
-- LEFT JOIN keeps departments with no manager or no employees. NVL2 shows 'No Manager' when there is no manager.
SELECT d.department_name,
       NVL2(m.employee_id, m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, m.employee_id, m.first_name, m.last_name
ORDER BY d.department_id;


-- ==================== SECTION D: SUBQUERIES ====================

-- D1: Uses subqueries only (no join).
-- The innermost subquery finds the course_id of the course with code CS202 (PL/SQL Programming),
-- so no course_id is hardcoded. The middle subquery finds the student_ids enrolled in that course.
-- The outer query returns the full names of those students using IN.
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (SELECT student_id
                     FROM enrollments
                     WHERE course_id = (SELECT course_id
                                        FROM courses
                                        WHERE course_code = 'CS202'))
ORDER BY student_id;

-- D2: Correlated subquery. For each course c in the outer query, the inner subquery calculates
-- that course's average score (it refers to c.course_id, which makes it correlated).
-- That average is compared with a second subquery that gives the overall average across all enrollments.
-- AVG ignores NULL scores, so ungraded enrollments do not affect either average.
SELECT c.course_name
FROM courses c
WHERE (SELECT AVG(e.score)
       FROM enrollments e
       WHERE e.course_id = c.course_id) > (SELECT AVG(score) FROM enrollments)
ORDER BY c.course_id;

-- D3: Correlated subquery. For each employee e in the outer query, the inner subquery finds the maximum
-- salary among employees in the SAME department (e2.department = e.department).
-- An employee is returned only when his or her salary equals that maximum. Ties would all be shown.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (SELECT MAX(e2.salary)
                  FROM employees e2
                  WHERE e2.department = e.department)
ORDER BY e.department;

-- D4: Uses NOT IN with a subquery. The subquery lists every course_id that appears in ENROLLMENTS,
-- and the outer query returns the courses whose course_id is NOT in that list (courses never enrolled in).
-- ENROLLMENTS.course_id has no NULL values, so NOT IN is safe here.
SELECT course_name
FROM courses
WHERE course_id NOT IN (SELECT course_id FROM enrollments);


-- ==================== SECTION E: DATA DEFINITION AND MANIPULATION ====================

-- E1: ALTER TABLE adds a new column advisor_id to STUDENTS.
-- REFERENCES employees(employee_id) creates a foreign key, so advisor_id must match a real employee_id (or be NULL).
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: UPDATE raises salary by 5% for every employee in the Engineering department.
-- salary * 1.05 adds 5% to the current salary. WHERE limits the change to that one department.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3a: SELECT used to confirm, before deleting, exactly which rows match the DELETE condition.
-- All three conditions (status, grade, score) must be true at once, so they are joined with AND.
SELECT enrollment_id, student_id, course_id, status, grade, score
FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;

-- E3b: DELETE removes exactly the rows the SELECT above identified. Same WHERE condition, so the same rows are affected.
DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;

-- E4a: CREATE VIEW saves this query under the name honor_roll, so it can be reused without retyping it.
-- The view selects the full name, GPA and enrollment date of every student with a GPA of 3.7 or higher.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- E4b: Checks the view by selecting everything from it, the same as querying a normal table.
SELECT * FROM honor_roll;

-- ==================== SECTION F: BONUS - WINDOW FUNCTION ====================

-- F1: RANK() OVER (...) ranks students by GPA. PARTITION BY enrollment_date treats each distinct
-- enrollment date as its own cohort, so ranking restarts at 1 for every new date.
-- ORDER BY gpa DESC inside OVER ranks the highest GPA as 1 within each cohort.
-- RANK() gives equal students the same rank and skips the next number (e.g. two students tied at rank 1
-- means the next student is rank 3, not 2).
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;