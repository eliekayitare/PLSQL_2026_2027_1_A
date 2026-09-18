-- ============================================================
-- INSY 8311 Database Development with PL/SQL
-- Assignment 1: SQL Mastery
-- Name: Desiree Monconjay Jacobs
-- Student ID: 25902
-- ============================================================

-- ============================================================
-- Section A: Filtering, Sorting, and Expressions
-- ============================================================

-- A1: List first name, last name, and email of students with GPA >= 3.5,
-- ordered from highest to lowest GPA
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: List Computer Science courses that carry 4 credits, showing course
-- name, course code, and instructor
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;

-- A3: Using CASE, classify each student's standing based on GPA:
-- Honors (>= 3.7), Good (3.0 to 3.69), Probation (below 3.0)
SELECT first_name, last_name, gpa,
    CASE
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;

-- A4: List students whose email domain is email.com and who enrolled on
-- or after 1-JAN-2024, showing name and enrollment date, sorted by
-- enrollment date (using enrollment_date from STUDENTS)
SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
    AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- ============================================================
-- Section B: Aggregation and Grouping
-- ============================================================

-- B1: For each department, show the average employee salary rounded to
-- 2 decimal places, ordered by average salary descending
SELECT department,
    ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- B2: Show each course's name and how many students are enrolled in it,
-- including courses with zero enrollments, ordered by enrollment count
-- descending (LEFT JOIN preserves courses with no enrollments)
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;

-- B3: Using HAVING, list only the courses that have more than 5 enrollments
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- B4: For each student, show full name and average score across their
-- enrollments, only including students with at least one non-NULL score,
-- rounded to 1 decimal place
SELECT s.first_name, s.last_name,
    ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name;

-- B5: Find the highest, lowest, and average GPA across all students,
-- each in its own labeled column
SELECT MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- ============================================================
-- Section C: Joins
-- ============================================================

-- C1: List each enrollment as student full name, course name, and grade,
-- using an inner join across students, enrollments, and courses
SELECT s.first_name || ' ' || s.last_name AS student_name,
    c.course_name,
    e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

-- C2: List every course together with the budget of the department that
-- offers it, matching on courses.department to departments.department_name.
-- Include courses even if no matching department budget is found (LEFT JOIN)
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name
ORDER BY c.course_name;

-- C3: Using a self-join on EMPLOYEES, list each employee's name next to
-- their manager's name. Employees with no manager show 'No Manager'
SELECT e.first_name || ' ' || e.last_name AS employee_name,
    CASE
        WHEN m.employee_id IS NULL THEN 'No Manager'
        ELSE m.first_name || ' ' || m.last_name
    END AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- C4: List all students who have no enrollments at all, using a JOIN and
-- filtering for the missing side (no subquery)
SELECT s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- C5: List every department with its manager's name (join manager_id to
-- employee_id) and the number of employees in that department (matched
-- by department name). One row per department.
SELECT d.department_name,
    m.first_name || ' ' || m.last_name AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;

-- ============================================================
-- Section D: Subqueries
-- ============================================================

-- D1: Using a subquery (not a join), list the names of students enrolled
-- in "PL/SQL Programming" (course code CS202)
SELECT first_name, last_name
FROM students
WHERE student_id IN (
    SELECT student_id
    FROM enrollments
    WHERE course_id = (
        SELECT course_id
        FROM courses
        WHERE course_code = 'CS202'
    )
);

-- D2: Using a correlated subquery, list every course whose average
-- enrollment score is above the overall average score across all enrollments
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);

-- D3: Using a correlated subquery, find the employee(s) with the highest
-- salary in their own department (salary equals the max salary among
-- employees in the same department)
SELECT e.first_name, e.last_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- D4: Using IN with a subquery, list the names of courses that have never
-- had a single enrollment (subquery finds course_ids in COURSES that do
-- not appear in ENROLLMENTS via MINUS)
SELECT course_name
FROM courses
WHERE course_id IN (
    SELECT course_id
    FROM courses
    MINUS
    SELECT course_id
    FROM enrollments
);
-- Verified: 0 rows returned. Confirmed independently via B2 (every course
-- had a nonzero enrollment count), so this is the correct result for this
-- dataset, not an error.

-- ============================================================
-- Section E: Data Definition & Manipulation
-- ============================================================

-- E1: Add a new column advisor_id to STUDENTS, referencing
-- employees(employee_id)
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: Raise the salary of every employee in the "Engineering" department
-- by 5%
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';
-- Verified: 6 rows updated, matching the Engineering employee count from C5

-- E3: Remove all enrollments with status = 'Active', grade = 'C', and a
-- score below 73. SELECT below was run first to confirm the affected rows
-- before executing the DELETE.
SELECT * FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;
-- Verified: 5 rows returned by the SELECT above before deleting

DELETE FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;
-- Verified: 5 rows deleted, matching the SELECT's row count exactly

-- E4: Create a view honor_roll showing full name, GPA, and enrollment date
-- of every student with GPA >= 3.7, ordered by GPA descending
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Verification query for the honor_roll view
SELECT * FROM honor_roll;
-- Verified: 17 rows returned, correctly sorted descending by GPA
