Section A

SELECT first_name, last_name, email 
FROM students 
WHERE gpa >= 3.5 
ORDER BY gpa DESC;

SELECT course_name, course_code, instructor 
FROM courses 
WHERE department = 'Computer Science' 
  AND credits = 4;

SELECT first_name, last_name,
CASE 
WHEN gpa >= 3.7 THEN 'Honors'
WHEN gpa >= 3.0 THEN 'Good'
ELSE 'Probation'
END AS standing
FROM students;

SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;


Section B

SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees 
GROUP BY department
ORDER BY avg_salary DESC;

SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

SELECT s.first_name || ' ' || s.last_name AS full_name, 
ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

SELECT MAX(gpa) AS highest_gpa, 
MIN(gpa) AS lowest_gpa, 
ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


Section C

SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

SELECT c.course_name, c.department, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

SELECT e.first_name || ' ' || e.last_name AS employee_name,
NVL2(m.first_name, m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

SELECT s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

SELECT d.department_name, m.first_name || ' ' || m.last_name AS manager_name,
COUNT(e.employee_id) AS total_employees
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name;


Section D

SELECT first_name, last_name
FROM students
WHERE student_id IN (
    SELECT student_id 
    FROM enrollments 
    WHERE course_id = (SELECT course_id FROM courses WHERE course_code = 'CS202')
);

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

SELECT e.first_name, e.last_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(emp.salary)
    FROM employees emp
    WHERE emp.department = e.department
);

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT DISTINCT course_id 
    FROM enrollments 
    WHERE course_id IS NOT NULL
);


Section E

ALTER TABLE students 
ADD advisor_id NUMBER REFERENCES employees(employee_id);

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

SELECT * 
FROM enrollments 
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

DELETE FROM enrollments
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

CREATE VIEW honor_roll AS
SELECT 
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT * FROM honor_roll;


Section F

SELECT 
first_name || ' ' || last_name AS student_name, enrollment_date, gpa,
DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students;