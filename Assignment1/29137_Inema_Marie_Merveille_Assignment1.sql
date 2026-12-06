
-- ============================================================
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 1: SQL MASTERY
-- Student: Inema Marie Merveille
-- Student ID: 29137
-- Database: Oracle XEPDB1
-- User: lecturer
-- Tool: Oracle SQL Developer
-- ============================================================


-- ============================================================
-- SECTION A: FILTERING, SORTING AND EXPRESSIONS
-- ============================================================


-- A1: List students with GPA of 3.5 or higher.
-- SELECT displays the required columns.
-- WHERE filters students whose GPA is at least 3.5.
-- ORDER BY GPA DESC sorts from highest to lowest.

SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2: List Computer Science courses carrying 4 credits.
-- AND requires both conditions to be true.
-- Only courses in Computer Science with 4 credits are displayed.

SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;


-- A3: Classify students according to their GPA.
-- CASE checks the GPA conditions in order.
-- Students with GPA >= 3.7 are Honors.
-- Students with GPA >= 3.0 are Good.
-- The remaining students are Probation.

SELECT
    first_name || ' ' || last_name AS student_name,
    CASE
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;


-- A4: Find students using the email.com domain
-- who enrolled on or after 1 January 2024.
-- LIKE filters the required email domain.
-- DATE specifies the date without format ambiguity.
-- ORDER BY arranges enrollment dates in ascending order.

SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- ============================================================
-- SECTION B: AGGREGATION AND GROUPING
-- ============================================================


-- B1: Calculate the average salary for each department.
-- AVG calculates the average salary.
-- ROUND displays the result to two decimal places.
-- GROUP BY groups employees by department.
-- ORDER BY sorts departments by average salary descending.

SELECT
    d.department_name,
    ROUND(AVG(e.salary), 2) AS avg_salary
FROM employees e
JOIN departments d
    ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY avg_salary DESC;


-- B2: Count enrollments for every course,
-- including courses with zero enrollments.
-- LEFT JOIN keeps all courses.
-- COUNT(enrollment_id) counts matching enrollments.
-- GROUP BY course_id and course_name identifies each course.

SELECT
    c.course_name,
    COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;


-- B3: List courses with more than 5 enrollments.
-- JOIN connects courses with their enrollments.
-- GROUP BY groups enrollments for each course.
-- HAVING filters groups with more than 5 enrollments.

SELECT
    c.course_name,
    COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;


-- B4: Calculate each student's average enrollment score.
-- WHERE removes enrollments with NULL scores.
-- AVG calculates the average score.
-- ROUND displays the average to one decimal place.
-- GROUP BY calculates the average for each student.

SELECT
    s.first_name || ' ' || s.last_name AS full_name,
    ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;


-- B5: Find the highest, lowest and average GPA.
-- MAX finds the highest GPA.
-- MIN finds the lowest GPA.
-- AVG calculates the average GPA.
-- All results are displayed in one row.

SELECT
    MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- ============================================================
-- SECTION C: JOINS
-- ============================================================


-- C1: List each enrollment with student name,
-- course name and grade.
-- INNER JOIN connects the three related tables.
-- STUDENTS provides student names.
-- COURSES provides course names.
-- ENROLLMENTS provides grades.

SELECT
    s.first_name || ' ' || s.last_name AS student_full_name,
    c.course_name,
    e.grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id;


-- C2: List every course with its department budget.
-- LEFT JOIN keeps every course even when
-- a matching department is not found.
-- Missing department budgets appear as NULL.

SELECT
    c.course_name,
    d.budget AS department_budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;


-- C3: Display every employee and their manager.
-- This is a self-join because EMPLOYEES is used twice.
-- emp represents the employee.
-- mgr represents the manager.
-- LEFT JOIN keeps employees without managers.
-- NVL replaces NULL with 'No Manager'.

SELECT
    emp.first_name || ' ' || emp.last_name AS employee_name,
    NVL(
        mgr.first_name || ' ' || mgr.last_name,
        'No Manager'
    ) AS manager_name
FROM employees emp
LEFT JOIN employees mgr
    ON emp.manager_id = mgr.employee_id;


-- C4: Find students who have no enrollments.
-- LEFT JOIN keeps all students.
-- WHERE IS NULL identifies students without
-- a matching enrollment record.

SELECT
    s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


-- C5: Display each department, its manager
-- and its total number of employees.
-- DEPARTMENTS is joined with EMPLOYEES twice.
-- The first join finds the department manager.
-- The second join counts employees in the department.
-- NVL displays 'No Manager' when no manager exists.
-- GROUP BY produces one row per department.

SELECT
    d.department_name,
    NVL(
        m.first_name || ' ' || m.last_name,
        'No Manager'
    ) AS manager_name,
    COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
    ON d.manager_id = m.employee_id
LEFT JOIN employees emp
    ON emp.department = d.department_name
GROUP BY
    d.department_name,
    d.manager_id,
    m.first_name,
    m.last_name;


-- ============================================================
-- SECTION D: SUBQUERIES
-- ============================================================


-- D1: Find students enrolled in PL/SQL Programming (CS202).
-- The innermost subquery finds the course_id for CS202.
-- The middle subquery finds students enrolled in that course.
-- The outer query displays the students' names.
-- IN allows multiple student IDs to be returned.

SELECT
    first_name || ' ' || last_name AS student_name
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


-- D2: Find courses whose average enrollment score
-- is greater than the overall average score.
-- The correlated subquery calculates the average
-- score for each individual course.
-- The second subquery calculates the overall average.
-- Only courses above the overall average are displayed.

SELECT
    c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);


-- D3: Find employees with the highest salary
-- in their own department.
-- The outer query selects employees.
-- The correlated subquery finds the maximum salary
-- in the same department as each employee.
-- Employees matching that maximum salary are displayed.

SELECT
    e1.first_name || ' ' || e1.last_name AS employee_name,
    e1.department,
    e1.salary
FROM employees e1
WHERE e1.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e1.department
);


-- D4: Find courses that have never had an enrollment.
-- NOT IN excludes course IDs found in ENROLLMENTS.
-- IS NOT NULL prevents NULL values from affecting
-- the NOT IN comparison.

SELECT
    course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
    WHERE course_id IS NOT NULL
);


-- ============================================================
-- SECTION E: DATA DEFINITION AND MANIPULATION
-- ============================================================


-- E1: Add advisor_id to the STUDENTS table.
-- ALTER TABLE modifies the existing table.
-- NUMBER defines the column data type.
-- REFERENCES creates a foreign key relationship
-- with EMPLOYEES(employee_id).

ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);


-- E2: Increase Engineering employee salaries by 5%.
-- UPDATE modifies employee salaries.
-- Multiplication by 1.05 increases salary by 5%.
-- WHERE ensures only Engineering employees are updated.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3: Preview Active C-grade enrollments
-- with scores below 73 before deleting them.
-- SELECT displays the records that will be affected.
-- Verify the returned records before executing DELETE.

SELECT *
FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;


-- E3: Delete the Active C-grade enrollments
-- with scores below 73.
-- The DELETE uses exactly the same conditions
-- as the SELECT preview above.

DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;


-- E4: Create the honor_roll view.
-- CREATE OR REPLACE VIEW creates the view
-- or replaces it if it already exists.
-- The view displays students with GPA >= 3.7.
-- It contains full name, GPA and enrollment date.

CREATE OR REPLACE VIEW honor_roll AS
SELECT
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7;


-- E4: Display and verify the honor_roll view.
-- ORDER BY arranges students from highest
-- to lowest GPA.

SELECT *
FROM honor_roll
ORDER BY gpa DESC;


-- ============================================================
-- SECTION F: BONUS
-- ============================================================


-- F1: Rank students by GPA within each enrollment-date cohort.
-- RANK() assigns a position according to GPA.
-- PARTITION BY restarts ranking for each enrollment date.
-- ORDER BY GPA DESC places the highest GPA first.
-- Tied GPAs receive the same rank.

SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    RANK() OVER (
        PARTITION BY enrollment_date
        ORDER BY gpa DESC
    ) AS gpa_rank
FROM students;


-- ============================================================
-- END OF ASSIGNMENT 1
-- ============================================================
