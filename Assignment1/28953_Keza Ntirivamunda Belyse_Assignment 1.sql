-- A1: This query lists the first name, last name, and email
-- of students whose GPA is 3.5 or higher.
-- WHERE filters students based on GPA.
-- ORDER BY GPA DESC sorts from highest GPA to lowest.
SELECT first_name,last_name,email 
FROM students 
   WHERE gpa >=3.5 
 ORDER BY gpa DESC;

-- A2: This query lists courses from the Computer Science department
-- that have 4 credits.
-- WHERE applies the department and credit conditions.
SELECT course_name,course_code,instructor 
FROM courses 
  WHERE department= 'Computer Science'
AND credits =4;

-- A3: This query uses CASE to classify each student according to GPA.
-- Students with a GPA of 3.7 or higher are classified as 'Honors'.
-- Students with a GPA from 3.0 to 3.69 are classified as 'Good'.
-- Students with a GPA below 3.0 are classified as 'Probation'.
SELECT first_name,last_name, 
    CASE 
WHEN gpa >= 3.7 
THEN 'Honors' WHEN gpa >= 3.0 
THEN 'Good' ELSE 'Probation'
    END AS standing 
FROM students;

-- A4: This query lists students whose email domain is email.com
-- and whose enrollment date is on or after 1 January 2024.
-- LIKE is used to identify the email.com domain.
-- WHERE filters the email and enrollment date.
-- ORDER BY sorts the students by enrollment date.
-- The enrollment_date used here comes from the STUDENTS table.
SELECT first_name,last_name,enrollment_date 
FROM students 
     WHERE email LIKE '%@email.com' 
  AND enrollment_date >= DATE '2024-01-01' 
ORDER BY enrollment_date;

-- B1: This query calculates the average salary for employees
-- in each department.
-- AVG calculates the average salary and ROUND limits it to 2 decimal places.
-- GROUP BY creates one result for each department.
-- ORDER BY DESC sorts departments from the highest average salary
-- to the lowest.
SELECT department,
ROUND(AVG(salary), 2)
 AS average_salary 
   FROM employees 
 GROUP BY department 
ORDER BY average_salary DESC;

-- B2: This query counts the number of students enrolled
-- in each course.
-- LEFT JOIN ensures that courses with zero enrollments
-- are also included.
-- COUNT(e.student_id) counts the enrolled students for each course.
-- GROUP BY creates one result for each course.
-- ORDER BY DESC puts courses with the most enrollments first.

SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: This query finds courses that have more than 5 enrollments.
-- COUNT counts the enrollment records for each course.
-- GROUP BY groups the enrollments by course.
-- HAVING filters the grouped results to keep only courses
-- with more than 5 enrollments.
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.student_id) > 5;

-- B4: This query calculates the average score for each student.
-- AVG ignores NULL scores automatically.
-- INNER JOIN includes only students who have enrollments.
-- The HAVING condition ensures that each student has at least
-- one non-NULL score.
-- ROUND limits the average score to 1 decimal place.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0;

-- B5: This query calculates the highest, lowest, and average GPA
-- of all students.
-- MAX finds the highest GPA.
-- MIN finds the lowest GPA.
-- AVG calculates the average GPA.
-- ROUND rounds the average GPA to 2 decimal places.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- C1: This query lists every enrollment together with
-- the student's full name, course name, and grade.
-- The STUDENTS table is joined to ENROLLMENTS using student_id.
-- The COURSES table is joined to ENROLLMENTS using course_id.
-- INNER JOIN returns only records with matching data in all three tables.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
INNER JOIN students s
    ON e.student_id = s.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;
    
-- C2: This query lists every course and the budget
-- of the department that offers the course.
-- LEFT JOIN ensures that every course remains in the result
-- even when there is no matching department.
-- The tables are matched using courses.department
-- and departments.department_name.
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;

-- C3: This query uses a self-join on the EMPLOYEES table
-- to display each employee beside their manager.
-- The employee's manager_id is matched with another employee's employee_id.
-- COALESCE replaces NULL with 'No Manager' for employees
-- who do not have a manager.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;

-- C4: This query finds students who have no enrollments.
-- LEFT JOIN keeps all students, including those without enrollments.
-- WHERE filters for students whose matching enrollment is NULL.
SELECT s.first_name,
       s.last_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- C5: This query lists every department, its manager,
-- and the number of employees in that department.
-- DEPARTMENTS is joined to EMPLOYEES to find the manager.
-- A second LEFT JOIN counts employees belonging to each department.
-- LEFT JOIN ensures departments with zero employees are also included.
-- GROUP BY produces one row per department.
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
         m.last_name;

-- D1: This query lists the names of students enrolled
-- in the PL/SQL Programming course.
-- The subquery first finds the course_id for course code CS202.
-- The main query then finds students whose student_id
-- appears in the corresponding enrollments.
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

-- D2: This query finds courses whose average enrollment score
-- is greater than the overall average score across all enrollments.
-- The correlated subquery calculates the average score for the
-- current course.
-- The second subquery calculates the overall average score.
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

-- D3: This query finds employees whose salary is the highest
-- within their own department.
-- The correlated subquery finds the maximum salary
-- for the current employee's department.
-- The outer query keeps employees whose salary equals that maximum.
SELECT first_name,
       last_name,
       department,
       salary
FROM employees e
WHERE salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- D4: This query lists courses that have never appeared
-- in the ENROLLMENTS table.
-- The subquery returns all course IDs that have enrollments.
-- NOT IN excludes those course IDs from the COURSES table.
SELECT Course_name
FROM Courses
WHERE Course_id NOT IN (
    SELECT Course_id
    FROM enrollments
);

-- E1: This statement adds an advisor_id column to the STUDENTS table.
-- The column stores the employee_id of a student's advisor.
ALTER TABLE students
ADD advisor_id NUMBER;
-- E1: This statement creates a foreign key constraint.
-- It ensures that advisor_id refers to a valid employee.
ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);

-- E2: This statement increases the salary of every employee
-- in the Engineering department by 5%.
-- The salary is multiplied by 1.05 to add 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3: This SELECT identifies the enrollments that will be deleted.
-- It selects records with Active status, grade C,
-- and a score below 73.
-- This allows the affected rows to be checked before deletion.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
-- E3: This DELETE removes enrollments with Active status,
-- grade C, and a score below 73.
-- The conditions are the same as the verification SELECT above.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4: This statement creates the honor_roll view.
-- The view contains students with a GPA of 3.7 or above.
-- The full name is created by combining first_name and last_name.
-- ORDER BY sorts students from the highest GPA to the lowest.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;
-- E4: This query checks the contents of the honor_roll view.
SELECT *
FROM honor_roll;

-- F1: This query ranks students by GPA within each enrollment date.
-- PARTITION BY creates a separate ranking group for each enrollment date.
-- RANK assigns the GPA ranking within each cohort.
-- ORDER BY GPA DESC gives the highest GPA rank 1.
SELECT first_name || ' ' || last_name AS student_name,enrollment_date,gpa,
 RANK() OVER (
    PARTITION BY enrollment_date
     ORDER BY gpa DESC
       ) AS gpa_rank
FROM students;


