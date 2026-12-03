
-- =========================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1: SQL Mastery
-- Student ID: 28838
-- Student Name: Iragena Liliane
-- Branch: 28838_iragena_liliane_assignment1
-- =========================================================


-- =========================================================
-- SECTION A: FILTERING, SORTING, AND EXPRESSIONS
-- =========================================================


-- ---------------------------------------------------------
-- A1 (3 points): Students with GPA of 3.5 or higher
-- Display first name, last name, and email.
-- Sort results from highest GPA to lowest GPA.
-- ---------------------------------------------------------

SELECT
    first_name,
    last_name,
    email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- =========================================================
-- END OF A1
-- =========================================================

-- ---------------------------------------------------------
-- A2 (3 points): Computer Science courses with 4 credits
-- Display course name, course code, and instructor.
-- Filter courses by department and number of credits.
-- ---------------------------------------------------------

SELECT
    course_name,
    course_code,
    instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- ---------------------------------------------------------
-- A3 (4 points): Student standing using CASE
-- Display each student's full name and standing.
-- GPA >= 3.7 is Honors.
-- GPA between 3.0 and 3.69 is Good.
-- GPA below 3.0 is Probation.
-- ---------------------------------------------------------

SELECT
    first_name || ' ' || last_name AS student_name,
    gpa,
    CASE
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students
ORDER BY gpa DESC;

-- ---------------------------------------------------------
-- A4 (5 points): Students with email.com domain
-- and enrollment date on or after 1 January 2024.
-- Use STUDENTS.ENROLLMENT_DATE, not ENROLLMENTS.
-- Sort results by enrollment date.
-- ---------------------------------------------------------

SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date
FROM students
WHERE LOWER(email) LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;
-- ---------------------------------------------------------
-- B1: Calculate the average salary for each department.
-- Round the average salary to 2 decimal places.
-- Display departments from highest average salary to lowest.
-- ---------------------------------------------------------

SELECT
    department,
    ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;
-- ---------------------------------------------------------
-- B2: Display every course and its enrollment count.
-- Include courses with zero enrollments.
-- ---------------------------------------------------------

SELECT
    c.course_name,
    COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;
-- ---------------------------------------------------------
-- B3: Display courses with more than 5 enrollments.
-- Group enrollments by course and filter using HAVING.
-- ---------------------------------------------------------

SELECT
    c.course_name,
    COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;
-- ---------------------------------------------------------
-- B4: Display each student's full name and average score.
-- Include only students who have at least one recorded score.
-- Round the average score to 1 decimal place.
-- ---------------------------------------------------------

SELECT
    s.first_name || ' ' || s.last_name AS student_name,
    ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY average_score DESC;
-- ---------------------------------------------------------
-- B5: Display the maximum, minimum, and average GPA
-- for all students.
-- ---------------------------------------------------------

SELECT
    MAX(gpa) AS maximum_gpa,
    MIN(gpa) AS minimum_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM students;
-- =========================================================
-- SECTION C: JOINS
-- =========================================================

-- ---------------------------------------------------------
-- C1: Display student full name, course name, and grade.
-- Join STUDENTS, ENROLLMENTS, and COURSES.
-- ---------------------------------------------------------

SELECT
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_name,
    e.grade
FROM students s
INNER JOIN enrollments e
    ON s.student_id = e.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id
ORDER BY student_name, c.course_name;
-- ---------------------------------------------------------
-- C2: Display every course and its department budget.
-- Include courses without a matching department.
-- ---------------------------------------------------------

SELECT
    c.course_name,
    c.department,
    d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name
ORDER BY c.course_name;
-- ---------------------------------------------------------
-- C3: Display each employee and their manager's full name.
-- Use a self join on the EMPLOYEES table.
-- Include employees who do not have a manager.
-- ---------------------------------------------------------

SELECT
    e.first_name || ' ' || e.last_name AS employee_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id
ORDER BY employee_name;
-- ---------------------------------------------------------
-- C4: Display students who have no enrollments.
-- Use LEFT JOIN and filter rows with no matching enrollment.
-- ---------------------------------------------------------

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL
ORDER BY student_name;
-- ---------------------------------------------------------
-- C5: Display each department, its manager, and employee count.
-- Include departments even if they have no employees.
-- ---------------------------------------------------------

SELECT
    d.department_name,
    m.first_name || ' ' || m.last_name AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
    ON d.manager_id = m.employee_id
LEFT JOIN employees e
    ON d.department_name = e.department
GROUP BY
    d.department_id,
    d.department_name,
    m.first_name,
    m.last_name
ORDER BY d.department_name;
-- =========================================================
-- SECTION D: SUBQUERIES
-- =========================================================

-- ---------------------------------------------------------
-- D1: Display students enrolled in PL/SQL Programming.
-- Use subqueries to identify the course and its students.
-- ---------------------------------------------------------

SELECT
    student_id,
    first_name,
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
)
ORDER BY last_name, first_name;
-- ---------------------------------------------------------
-- D2: Display courses whose average enrollment score
-- is greater than the overall average score.
-- Use a correlated subquery.
-- ---------------------------------------------------------

SELECT
    c.course_id,
    c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
      AND e.score IS NOT NULL
) > (
    SELECT AVG(score)
    FROM enrollments
    WHERE score IS NOT NULL
)
ORDER BY c.course_name;
-- ---------------------------------------------------------
-- D3: Display employees earning the highest salary
-- in their respective departments.
-- Use a correlated subquery.
-- ---------------------------------------------------------

SELECT
    e.employee_id,
    e.first_name,
    e.last_name,
    e.department,
    e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
)
ORDER BY e.department;
-- ---------------------------------------------------------
-- D4: Display courses that have never been enrolled in.
-- Use a NOT IN subquery.
-- ---------------------------------------------------------

SELECT
    course_id,
    course_name,
    course_code
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
)
ORDER BY course_name;
-- =========================================================
-- SECTION E: DDL AND DML
-- =========================================================

-- ---------------------------------------------------------
-- E1: Add ADVISOR_ID to STUDENTS as a foreign key
-- referencing EMPLOYEES(EMPLOYEE_ID).
-- ---------------------------------------------------------

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);
-- ---------------------------------------------------------
-- E2: Increase salaries of all Engineering employees by 5%.
-- ---------------------------------------------------------

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;
-- ---------------------------------------------------------
-- E3: Preview enrollments that meet the deletion conditions.
-- Active students, grade C, and score below 73.
-- ---------------------------------------------------------

SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    s.status,
    e.grade,
    e.score
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
WHERE s.status = 'Active'
  AND e.grade = 'C'
  AND e.score < 73;
  -- ---------------------------------------------------------
-- E3: Delete enrollments for Active students
-- with grade C and score below 73.
-- ---------------------------------------------------------

DELETE FROM enrollments e
WHERE e.grade = 'C'
  AND e.score < 73
  AND EXISTS (
      SELECT 1
      FROM students s
      WHERE s.student_id = e.student_id
        AND s.status = 'Active'
  );

COMMIT;
-- ---------------------------------------------------------
-- E4: Create a view for students with GPA of 3.7 or higher.
-- Display full name, GPA, and enrollment date.
-- ---------------------------------------------------------

CREATE OR REPLACE VIEW honor_roll AS
SELECT
    first_name || ' ' || last_name AS student_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7;
-- F1: Rank students by GPA within each enrollment-date cohort.
-- PARTITION BY separates students by enrollment date.
-- RANK assigns a position based on GPA within each cohort.

SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    RANK() OVER (
        PARTITION BY enrollment_date
        ORDER BY gpa DESC
    ) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;