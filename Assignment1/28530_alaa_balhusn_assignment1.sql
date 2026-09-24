-- A1: List the first name, last name, and email of students
-- with a GPA of 3.5 or higher, ordered from highest to lowest GPA.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2: List all Computer Science courses that carry 4 credits.
-- Display the course name, course code, and instructor.
SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;

-- A3: Classify every student based on GPA using CASE.
-- GPA 3.7 or higher = Honors
-- GPA 3.0 to 3.69 = Good
-- GPA below 3.0 = Probation

SELECT first_name,
       last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4: List students whose email domain is email.com
-- and whose enrollment date is on or after January 1, 2024.
-- The enrollment_date is taken from the STUDENTS table.

SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- B1: Calculate the average salary of employees
-- for each department.
-- Round the average to 2 decimal places and order
-- departments from highest to lowest average salary.

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- B2: Count the number of students enrolled in each course.
-- A LEFT JOIN is used so that courses with zero enrollments
-- are also included in the result.

SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: List courses that have more than 5 enrollments.
-- GROUP BY creates one group for each course,
-- and HAVING filters the groups to those with more than 5 enrollments.

SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.course_id) > 5
ORDER BY enrollment_count DESC;

-- B4: Calculate the average score for each student
-- across all of their enrollments.
-- Only students with at least one non-NULL score are included.
-- The average is rounded to 1 decimal place.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY average_score DESC;

-- B5: Find the highest, lowest, and average GPA
-- of all students in a single query.

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- C1: List every enrollment with the student's full name,
-- course name, and grade.
-- An INNER JOIN is used across STUDENTS, ENROLLMENTS,
-- and COURSES.

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
        ON s.student_id = e.student_id
INNER JOIN courses c
        ON e.course_id = c.course_id;
        
-- C2: List every course together with the budget of its department. A LEFT JOIN is used so that courses without a
--matching department are also included.

SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
       ON c.department = d.department_name;    
       
-- C3: List each employee and their manager.
-- Employees without a manager are displayed as "No Manager".

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE
           WHEN m.employee_id IS NULL THEN 'No Manager'
           ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id;
       
-- C4: List students who have no enrollments.
-- A LEFT JOIN is used to keep all students,
-- and students with no matching enrollment are identified
-- by a NULL enrollment.

SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
       ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- C5: List every department with its manager
-- and the number of employees in that department.
-- A LEFT JOIN is used so every department is included,
-- even if it has no employees.
SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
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

-- D1: List students who are enrolled in PL/SQL Programming.
-- A subquery is used to find the course_id for course code CS202.
-- The outer query then finds students enrolled in that course.

SELECT s.first_name,
       s.last_name
FROM students s
WHERE s.student_id IN (
    SELECT e.student_id
    FROM enrollments e
    WHERE e.course_id = (
        SELECT c.course_id
        FROM courses c
        WHERE c.course_code = 'CS202'
    )
);

-- D2: Find courses whose average enrollment score
-- is greater than the overall average score across
-- all enrollments.
-- The first subquery is correlated with the outer course.

SELECT c.course_name,
       ROUND(
           (SELECT AVG(e1.score)
            FROM enrollments e1
            WHERE e1.course_id = c.course_id), 1
       ) AS course_average
FROM courses c
WHERE (SELECT AVG(e2.score)
       FROM enrollments e2
       WHERE e2.course_id = c.course_id)
      >
      (SELECT AVG(e3.score)
       FROM enrollments e3
       WHERE e3.score IS NOT NULL);

-- D3: Find employees who have the highest salary
-- within their own department.
-- The subquery is correlated with the employee's department.

SELECT e.first_name,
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
-- D4: List courses that have never had any enrollments.
-- The subquery finds all course IDs that appear in ENROLLMENTS.
-- The outer query returns courses whose IDs are not in that list.

SELECT course_name,
       course_code
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);

-- E1: Add an advisor_id column to the STUDENTS table.
-- The column references employee_id in the EMPLOYEES table.

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);

-- E2: Increase the salary of every employee
-- in the Engineering department by 5%.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;

-- E3: Check the enrollments that will be deleted.
-- These are active enrollments with grade C and a score below 73.

SELECT *
FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;

-- E3: Delete active enrollments with grade C
-- and a score below 73.

DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;

COMMIT;

-- E4: Create an honor_roll view for students
-- with a GPA of 3.7 or higher.

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;

SELECT *
FROM honor_roll
ORDER BY gpa DESC;

-- F1 Bonus: Rank students by GPA within their enrollment cohort.
-- Students with the same enrollment date form one cohort.
-- DENSE_RANK gives the same rank to students with the same GPA.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       DENSE_RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa_rank;