 --A1– Students with GPA 3.5 or higher
 select first_name , last_name , email, gpa from students where gpa>= 3.5 order by gpa desc;
 --A2– Computer Science courses with 4 credits
 select course_name , course_code, instructor from courses where department = 'Computer Science' and credits = 4;
 --A3– Student standing using CASE
 select first_name ,last_name,case
 when gpa>=3.7 then 'Honors'
 when gpa >=3.0 and gpa <=3.6 then 'Good'
 else 'Probation'
 end as GPA_classification
 from students;
--A4–Students with email.com and enrollment date from 2024
select first_name,enrollment_date from students where email like '%email.com' and enrollment_date >= DATE '2024-01-01' order by enrollment_date;
--B1– Average salary by department
select department, round (avg(salary),2) as average_salary from employees  group by department order by average_salary desc;
--B2– Number of students in each course
SELECT 
    c.course_name, COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;
--B3– Courses with more than 5 enrollments
SELECT 
    c.course_name,
    COUNT(e.course_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.course_id) > 5;
--B4– Average score for each student
SELECT
    s.first_name || ' ' || s.last_name AS full_name,
    ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0;
--B5– Highest, lowest and average GPA
select  (max(gpa))as highest_gpa , (min(gpa)) as lowest_gpa , count (avg(gpa))as average_gpa from students group by gpa;
--C1– Student, course and grade
SELECT
    s.first_name || ' ' || s.last_name AS student_full_name,
    c.course_name,
    e.grade
FROM students s
INNER JOIN enrollments e
    ON s.student_id = e.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;
  --C2– Courses and department budget
    SELECT
    c.course_name,
    d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;
  --C3– Employees and managers
   SELECT
    e.first_name AS employee_name,
    NVL(m.first_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;
  --C4– Students with no enrollments
    SELECT
    s.first_name || ' ' || s.last_name AS student_full_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;
--C5– Departments, managers and employee count
SELECT
    d.department_name,
    e_manager.first_name AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e_manager
    ON d.manager_id = e_manager.employee_id
LEFT JOIN employees e
    ON d.department_name = e.department
GROUP BY
    d.department_name,
    e_manager.first_name;
  --D1– Students enrolled in PL/SQL Programming
    SELECT first_name || ' ' || last_name AS student_name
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
--D2– Courses with average score above the overall averag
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
--D3– Highest-paid employee in each department
SELECT employee_id, first_name, last_name, department, salary
FROM employees e
WHERE salary = (
    SELECT MAX(salary)
    FROM employees
    WHERE department = e.department
);
--D4– Courses with no enrollments
SELECT course_name
FROM courses
WHERE course_id IN (
    SELECT course_id FROM courses
    MINUS
    SELECT course_id FROM enrollments
);
--E1– Adding advisor_id
ALTER TABLE students
ADD (
    advisor_id NUMBER,
    CONSTRAINT fk_students_advisor
        FOREIGN KEY (advisor_id)
        REFERENCES employees(employee_id)
);
--E2– Increasing Engineering salaries
UPDATE employees
SET salary = salary * .05
WHERE department IN (
    SELECT department_name
    FROM departments
    WHERE department_name = 'Engineering'
);  
--E3– Deleting selected enrollments
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  --E4– Creating the honor_roll view
  CREATE VIEW honor_roll AS
SELECT
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;
SELECT * FROM honor_roll;
--F1– Ranking students by GPA
SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    RANK() OVER (
        PARTITION BY enrollment_date
        ORDER BY gpa DESC
    ) AS gpa_rank
FROM students;
