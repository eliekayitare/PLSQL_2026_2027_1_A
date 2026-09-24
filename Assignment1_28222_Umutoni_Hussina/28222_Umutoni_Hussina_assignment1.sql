-- ============================================================
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 1: SQL MASTERY
-- ============================================================
-- Student Name: UMUTONI Hussina
-- Student ID: 28222
-- Course: PL/SQL
-- University: Adventist University of Central Africa
-- Date: 24 September 2026
-- ============================================================


-- ============================================================
-- SECTION A: FILTERING, SORTING, AND EXPRESSIONS
-- ============================================================


-- A1: List the first name, last name, and email of students
-- with a GPA of 3.5 or higher, ordered from highest GPA
-- to lowest GPA.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2: List all Computer Science courses that carry 4 credits,
-- showing the course name, course code, and instructor.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


-- A3: Classify every student according to GPA.
-- GPA 3.7 or higher = Honors
-- GPA 3.0 to 3.69 = Good
-- GPA below 3.0 = Probation

SELECT first_name,
       last_name,
       gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


-- A4: List students whose email domain is email.com
-- and whose enrollment date is on or after 1-JAN-2024.

SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE LOWER(email) LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- ============================================================
-- SECTION B: AGGREGATION AND GROUPING
-- ============================================================


-- B1: Calculate the average salary of employees for each
-- department, rounded to two decimal places, and order
-- departments by average salary in descending order.

SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
JOIN employees e
     ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY average_salary DESC;


-- B2: Count the number of enrollments for every course.
-- A LEFT JOIN is used so that courses with zero enrollments
-- are also included.

SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
GROUP BY c.course_id,
         c.course_name
ORDER BY enrollment_count DESC;


-- B3: List courses that have more than 5 enrollments.
-- HAVING is used to filter the grouped results.

SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON e.course_id = c.course_id
GROUP BY c.course_id,
         c.course_name
HAVING COUNT(e.course_id) > 5;


-- B4: Calculate each student's average enrollment score.
-- Only students with at least one non-NULL score are included.
-- The average is rounded to one decimal place.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id,
         s.first_name,
         s.last_name;


-- B5: Find the highest GPA, lowest GPA, and average GPA
-- across all students.

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- ============================================================
-- SECTION C: JOINS
-- ============================================================


-- C1: List every enrollment with the student's full name,
-- course name, and grade using INNER JOINs.

SELECT s.first_name || ' ' || s.last_name AS student_full_name,
       c.course_name,
       e.grade
FROM enrollments e
INNER JOIN students s
        ON e.student_id = s.student_id
INNER JOIN courses c
        ON e.course_id = c.course_id;


-- C2: List every course together with the budget of its
-- department. A LEFT JOIN keeps courses even when there
-- is no matching department.

SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
       ON c.department = d.department_name;


-- C3: List each employee alongside their manager.
-- EMPLOYEES is joined to itself using manager_id.
-- Employees without a manager display 'No Manager'.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name,
           'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id;


-- C4: Find students who have no enrollments.
-- The LEFT JOIN keeps all students while the NULL filter
-- identifies students without matching enrollments.

SELECT s.first_name,
       s.last_name
FROM students s
LEFT JOIN enrollments e
       ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


-- C5: List every department, its manager's name, and the
-- number of employees in that department.

SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name,
           'No Manager') AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
       ON d.manager_id = m.employee_id
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_name;


-- ============================================================
-- SECTION D: SUBQUERIES
-- ============================================================


-- D1: List the names of students enrolled in PL/SQL
-- Programming (course code CS202).
-- A subquery is used to identify the relevant course
-- and enrollment records.

SELECT first_name,
       last_name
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


-- D2: List courses whose average enrollment score is above
-- the overall average score across all enrollments.
-- The first subquery is correlated with the outer course.

SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e1.score)
    FROM enrollments e1
    WHERE e1.course_id = c.course_id
) > (
    SELECT AVG(e2.score)
    FROM enrollments e2
);


-- D3: Find employees with the highest salary in their
-- respective departments using a correlated subquery.

SELECT e.first_name,
       e.last_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);


-- D4: List courses that have never had an enrollment.
-- IN with a subquery is used to identify course IDs that
-- appear in the enrollments table.

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);


-- ============================================================
-- SECTION E: DATA DEFINITION AND MANIPULATION
-- ============================================================


-- E1: Add an advisor_id column to STUDENTS and create
-- a foreign key referencing EMPLOYEES(employee_id).

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);


-- E2: Increase the salary of every employee in the
-- Engineering department by 5%.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3: Delete all Active enrollments with grade C
-- and a score below 73.

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E4: Create the honor_roll view containing students with
-- GPA of 3.7 or above, showing full name, GPA, and
-- enrollment date, ordered by GPA descending.

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;


-- E4 Verification: Display the contents of the honor_roll view.

SELECT *
FROM honor_roll;


-- ============================================================
-- SECTION F: BONUS
-- ============================================================


-- F1 BONUS: Rank students by GPA within their enrollment-date
-- cohort using the RANK() window function.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa_rank;


-- ============================================================
-- END OF ASSIGNMENT 1
-- ============================================================
