-- Display all tables available in the lecturer database
SELECT table_name
FROM user_tables
ORDER BY table_name;
-- Display the columns and data types of the STUDENTS table
DESC STUDENTS;
DESC STUDENTS;
-- Display the columns and data types of the COURSES table
DESC COURSES;
DESC COURSES;
-- Display the columns and data types of the ENROLLMENTS table
DESC ENROLLMENTS;
DESC ENROLLMENTS;
-- Display the columns and data types of the EMPLOYEES table
DESC EMPLOYEES;
-- Display the columns and data types of the DEPARTMENTS table
DESC DEPARTMENTS;


 --A1.: List students with a GPA of 3.5 or higher,
 --showing their first name, last name, and email,
 --ordered from the highest GPA to the lowest.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: List Computer Science courses that have 4 credits,
-- showing the course name, course code, and instructor.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;

-- A3: Classify every student according to their GPA.
-- GPA 3.7 or higher is Honors, 3.0 to 3.69 is Good,
-- and anything below 3.0 is Probation.

SELECT first_name,
       last_name,
       gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4: List students whose email uses the email.com domain
-- and whose enrollment date is on or after January 1, 2024.
-- Show their names and enrollment dates, sorted by enrollment date.

SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- B1: Calculate the average salary for each department.
-- Round the average salary to two decimal places
-- and display departments from highest to lowest average salary.

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- B2: Count the number of students enrolled in each course.
-- A LEFT JOIN keeps courses with zero enrollments in the result.
-- The grouping is done by course ID and course name.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: List only the courses that have more than 5 enrollments.
-- GROUP BY creates one group for each course,
-- and HAVING filters those groups based on their enrollment count.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- B4: Calculate the average score for each student.
-- Only students with at least one non-NULL score are included.
-- The average score is rounded to 1 decimal place.

SELECT s.first_name,
       s.last_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY average_score DESC;

-- B5: Find the highest, lowest, and average GPA across all students.
-- Each result is displayed in its own labeled column.

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- C1: List each enrollment with the student's full name,
-- course name, and grade.
-- An INNER JOIN is used across STUDENTS, ENROLLMENTS, and COURSES.

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
    ON s.student_id = e.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;
    
    -- C2: List every course together with the budget
-- of the department that offers the course.

SELECT c.course_name,
       c.department,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;
    
    -- C3: List every employee's name next to their manager's name.
-- A self-join is used because both employee and manager
-- information comes from the EMPLOYEES table.
-- Employees without a manager are shown as 'No Manager'.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;
    SELECT COUNT(*) AS total_employees
FROM employees;

SELECT employee_id,
       first_name,
       last_name,
       department,
       manager_id
FROM employees
ORDER BY employee_id;
SELECT employee_id,
       first_name,
       last_name,
       department,
       manager_id
FROM employees
WHERE employee_id > 40
ORDER BY employee_id;
SELECT *
FROM employees
WHERE employee_id >= 41
ORDER BY employee_id;
SELECT employee_id, first_name, last_name, manager_id
FROM employees
WHERE manager_id IN (41, 42, 43, 44);

DELETE FROM employees
WHERE employee_id > 40;

COMMIT;

SELECT COUNT(*) AS total_employees
FROM employees;

-- C4: List all students who have no enrollments.
-- A LEFT JOIN keeps all students, while the NULL check
-- identifies students who have no matching enrollment.

SELECT s.student_id,
       s.first_name,
       s.last_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

-- C5: List every department with the name of its manager
-- and the number of employees in that department.
-- DEPARTMENTS.manager_id is matched with EMPLOYEES.employee_id.
-- Employees are counted by matching EMPLOYEES.department
-- with DEPARTMENTS.department_name.
-- GROUP BY produces one row for each department.

SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
    ON d.manager_id = m.employee_id
LEFT JOIN employees e
    ON d.department_name = e.department
GROUP BY d.department_id,
         d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_name;

-- D1: List the names of students enrolled in PL/SQL Programming.
-- A subquery is used to find the course_id for course code CS202.
-- The main query then finds students whose student_id appears
-- in the enrollments for that course.

SELECT s.first_name || ' ' || s.last_name AS student_name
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

-- D2: List courses whose average enrollment score
-- is above the overall average score across all enrollments.
-- A correlated subquery compares each course's average score
-- with the overall average score.

SELECT c.course_name,
       (
           SELECT AVG(e1.score)
           FROM enrollments e1
           WHERE e1.course_id = c.course_id
       ) AS average_score
FROM courses c
WHERE (
           SELECT AVG(e2.score)
           FROM enrollments e2
           WHERE e2.course_id = c.course_id
      ) > (
           SELECT AVG(e3.score)
           FROM enrollments e3
      );
      
      -- D3: Find the employee(s) with the highest salary
-- in their own department.
-- A correlated subquery finds the maximum salary
-- for the employee's department.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- D4: List courses that have never had a single enrollment.
-- The IN subquery finds course IDs that appear in ENROLLMENTS.
-- Courses whose IDs are not in that list have never been enrolled.

SELECT c.course_name
FROM courses c
WHERE c.course_id NOT IN (
    SELECT e.course_id
    FROM enrollments e
);

-- E1: Add advisor_id to the STUDENTS table.
-- The column stores the employee_id of a student's advisor.
-- The foreign key ensures that the advisor_id refers to
-- an existing employee.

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

-- E3: Preview the enrollments that will be deleted.
-- We first select the rows with Active status,
-- grade C, and score below 73 before deleting them.

SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  -- E3: Delete the enrollments confirmed by the SELECT above.
-- Only Active enrollments with grade C and score below 73
-- are removed.

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
  SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
  -- E4: Create the honor_roll view.
-- The view shows students with GPA of 3.7 or above,
-- including their full name, GPA, and enrollment date.
-- Results are ordered from highest GPA to lowest GPA.

CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;


-- F1: Rank students by GPA within their enrollment-date cohort.
-- Each distinct enrollment_date is treated as a cohort.
-- RANK() assigns the GPA ranking within each cohort.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;


SELECT * FROM honor_roll;

COMMIT;