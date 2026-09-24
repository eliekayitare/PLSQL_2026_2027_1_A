-- Student: ISHIMWE Melissa
-- ID: 28478
-- Course: INSY 8311 - Database Development with PL/SQL
-- Assignment 1: SQL Mastery


-- A1: students with GPA >= 3.5, highest to lowest
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2: Computer Science courses with 4 credits
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' AND credits = 4;


-- A3: student standing using CASE
SELECT first_name, last_name,
  CASE
    WHEN gpa >= 3.7 THEN 'Honors'
    WHEN gpa >= 3.0 THEN 'Good'
    ELSE 'Probation'
  END AS standing
FROM students;


-- A4: students with email.com domain enrolled on or after 01-JAN-2024
SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- B1: average salary per department, highest first
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;


-- B2: enrollment count per course including zero enrollments
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


-- B3: courses with more than 5 enrollments
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5;


-- B4: average score per student where at least one score is not null
SELECT s.first_name, s.last_name,
  ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name;


-- B5: highest, lowest, and average GPA across all students
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- C1: student full name, course name, and grade using inner join
SELECT s.first_name || ' ' || s.last_name AS full_name,
       c.course_name,
       e.grade
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
JOIN courses c ON e.course_id = c.course_id;


-- C2: every course with its department budget, including unmatched courses
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;


-- C3: each employee with their manager name, No Manager if none
SELECT e.first_name || ' ' || e.last_name AS employee,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;


-- C4: students with no enrollments at all using left join
SELECT s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;


-- C5: each department with manager name and employee count
SELECT d.department_name,
       e.first_name || ' ' || e.last_name AS manager,
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e ON d.manager_id = e.employee_id
LEFT JOIN employees emp ON d.department_name = emp.department
GROUP BY d.department_name, e.first_name, e.last_name;


-- D1: students enrolled in PL/SQL Programming (CS202) using subquery
SELECT first_name, last_name
FROM students
WHERE student_id IN (
  SELECT student_id FROM enrollments
  WHERE course_id = (
    SELECT course_id FROM courses WHERE course_code = 'CS202'
  )
);


-- D2: courses with average score above overall average using correlated subquery
SELECT course_name
FROM courses c
WHERE (
  SELECT AVG(score) FROM enrollments e WHERE e.course_id = c.course_id
) > (
  SELECT AVG(score) FROM enrollments
);


-- D3: employee with highest salary in their own department using correlated subquery
SELECT first_name, last_name, department, salary
FROM employees e
WHERE salary = (
  SELECT MAX(salary) FROM employees m WHERE m.department = e.department
);


-- D4: courses with no enrollments using IN with subquery
SELECT course_name
FROM courses
WHERE course_id NOT IN (
  SELECT course_id FROM enrollments
);


-- E1: add advisor_id column to students referencing employees
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);


-- E2: raise salary by 5% for Engineering department employees
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3: select to confirm rows before deleting
SELECT * FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- delete those rows
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E4: create honor_roll view
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- check the view
SELECT * FROM honor_roll;


-- F1 bonus: rank students by GPA within enrollment cohort
SELECT first_name || ' ' || last_name AS full_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students;
