-- A1: List the first name, last name, and email of students
-- whose GPA is 3.5 or higher, ordered from highest GPA to lowest.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2: List Computer Science courses with exactly 4 credits.
-- Show the course name, course code, and instructor.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3: Classify every student based on GPA.
-- GPA 3.7 or higher is Honors, 3.0 to 3.69 is Good,
-- and below 3.0 is Probation.

SELECT first_name,
       last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4: List students whose email uses the email.com domain
-- and whose enrollment date is on or after January 1, 2024.
-- Results are ordered by enrollment date.

SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- B1: Calculate the average salary for each department.
-- Round the average salary to 2 decimal places and order
-- departments from the highest average salary to the lowest.

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- B2: List each course and the number of students enrolled in it.
-- Include courses with zero enrollments and order by enrollment
-- count from highest to lowest.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;

-- B3: List courses with more than 5 enrollments.
-- Use HAVING to filter the grouped enrollment counts.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- B4: Display each student's full name and average score.
-- Include only students with at least one non-null score.
-- Round the average score to 1 decimal place.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name
ORDER BY average_score DESC;

-- B5: Display the highest GPA, lowest GPA, and average GPA
-- for all students in one query.

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- C1: List each enrolled student's full name, course name, and grade.
-- Use INNER JOIN to connect students, enrollments, and courses.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
        ON s.student_id = e.student_id
INNER JOIN courses c
        ON e.course_id = c.course_id;

-- C2: Show every course and the budget of its department.
-- Include courses even when they have no matching department.

SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
       ON c.department = d.department_name;

-- C3: Show each employee with the name of their manager.
-- Employees without a manager should display 'No Manager'.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id;

-- C4: List students who have no enrollments.
-- Use a LEFT JOIN and identify students with no matching enrollment.

SELECT s.first_name || ' ' || s.last_name AS full_name
FROM students s
LEFT JOIN enrollments e
       ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


-- C5: Show each department, its manager name, and employee count.
-- Include departments even if they have no employees.

SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
       ON d.manager_id = m.employee_id
LEFT JOIN employees e
       ON d.department_name = e.department
GROUP BY d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_name;


-- D1: List the names of students enrolled in PL/SQL Programming (CS202).
-- Use a subquery instead of a JOIN.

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


-- D2: List courses whose average enrollment score is higher
-- than the overall average enrollment score.
-- Use a correlated subquery.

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


-- D3: Find the employee(s) with the highest salary in their own department.
-- Use a correlated subquery to compare each employee's salary
-- with the maximum salary in the same department.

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


-- D4: List the names of courses that have never had a single enrollment.
-- Use a subquery to find courses that do not appear in enrollments.

SELECT c.course_name
FROM courses c
WHERE c.course_id NOT IN (
SELECT e.course_id
FROM enrollments e
);


-- E1: Add an advisor_id column to the students table.
-- The advisor_id references employee_id in the employees table.

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);


-- E2: Increase the salary of every employee in the Engineering
-- department by 5%.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3: First select the enrollments with Active status, grade C,
-- and score below 73 to confirm which rows will be deleted.

SELECT *
FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;

-- Delete the enrollments that meet the same conditions.

DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;


-- E4: Create a view showing students with a GPA of 3.7 or above.
-- The view displays the student's full name, GPA, and enrollment date,
-- ordered from highest GPA to lowest GPA.

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
gpa,
enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Check the honor_roll view.

SELECT * FROM honor_roll;


-- F1: Rank students by GPA within their enrollment-date cohort.

SELECT first_name || ' ' || last_name AS full_name,
enrollment_date,
gpa,
RANK() OVER (
PARTITION BY enrollment_date
ORDER BY gpa DESC
) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;
