--selecting students based on their gpa but for those above or equal to 3.5
SELECT first_name, last_name, email
FROM   students
WHERE  gpa >= 3.5
ORDER  BY gpa DESC;

--showing courses,course code with 4 credits and instructors who teach them in computer science department
SELECT course_name, course_code, instructor
FROM   courses
WHERE  department = 'Computer Science'
AND    credits = 4;

-- grading students from honors to probation based on their gpa rankings
SELECT first_name || ' ' || last_name AS student_name, gpa,
       CASE
       WHEN gpa >= 3.7 THEN 'Honors'
       WHEN gpa >= 3.0 THEN 'Good' 
       ELSE 'Probation'          
       END AS standing FROM   students;

--showing students that enrolled on 2024-01-01 and their email addresses 
SELECT first_name || ' ' || last_name AS student_name, enrollment_date
FROM   students
WHERE  email LIKE '%@email.com'
AND    enrollment_date >= DATE '2024-01-01'
ORDER  BY enrollment_date;

--showing average salaries accourding to their departments in descending order
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM   employees
GROUP  BY department
ORDER  BY avg_salary DESC;

--showing courses and enrolled in  number of students
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
LEFT   JOIN enrollments e ON e.course_id = c.course_id
GROUP  BY c.course_id, c.course_name
ORDER  BY enrollment_count DESC;

--showing students in courses with enrollment id greater than 5 in descending order
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
GROUP  BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER  BY enrollment_count DESC;

--showing students and their average score
SELECT s.first_name || ' ' || s.last_name AS student_name,
ROUND(AVG(e.score), 1)             AS avg_score
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name
ORDER  BY avg_score DESC;

--showing highest,lowest and average gpa
SELECT MAX(gpa)  AS highest_gpa,
 MIN(gpa)  AS lowest_gpa,
 ROUND(AVG(gpa), 2) AS average_gpa  FROM   students;

--showing students and courses enrolled in with corresponding grades they have in those courses
SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id;

---shows course names and the departments they belong in
SELECT c.course_name, c.department, d.budget
FROM   courses c
LEFT   JOIN departments d ON c.department = d.department_name;

--shows the employee names and his/her manager 
SELECT e.first_name || ' ' || e.last_name AS employee_name,
NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM   employees e
LEFT   JOIN employees m ON e.manager_id = m.employee_id;

--shows student id and its corresponding registered student name
SELECT s.student_id,  s.first_name || ' ' || s.last_name AS student_name
FROM   students s
LEFT   JOIN enrollments e ON e.student_id = s.student_id
WHERE  e.enrollment_id IS NULL;

--shows the department names and their corresponding department managers
SELECT d.department_name, m.first_name || ' ' || m.last_name AS manager_name,
 COUNT(e.employee_id)   AS employee_count
FROM   departments d
LEFT   JOIN employees m ON d.manager_id = m.employee_id
LEFT   JOIN employees e ON e.department = d.department_name
GROUP  BY d.department_id, d.department_name, m.first_name, m.last_name
ORDER  BY d.department_name;

--shows students enrolled in the course with course code id= CS202   
SELECT first_name || ' ' || last_name AS student_name
FROM   students  WHERE  student_id IN (SELECT student_id  FROM   enrollments
WHERE  course_id = (SELECT course_id FROM   courses
WHERE  course_code = 'CS202'));

--shows students with enrolled course id greater than average score
SELECT c.course_name
FROM   courses c  WHERE  (SELECT AVG(e.score)  FROM   enrollments e
WHERE  e.course_id = c.course_id) > (SELECT AVG(score) FROM enrollments);

--shows employee with higher salaries in each departments
SELECT e.first_name || ' ' || e.last_name AS employee_name, e.department, e.salary FROM   employees e
WHERE  e.salary = (SELECT MAX(e2.salary)
FROM   employees e2
WHERE  e2.department = e.department)
ORDER  BY e.department;

--shows courses names where corresponding course id are not null(0) and not in enrollment table
SELECT course_name
FROM   courses
WHERE  course_id NOT IN (SELECT course_id
 FROM   enrollments
 WHERE  course_id IS NOT NULL);

--editing students table by adding advisor_id column from foreign key student_advisor referencing employee_id
ALTER TABLE students
ADD advisor_id NUMBER
CONSTRAINT fk_students_advisor REFERENCES employees(employee_id);

--shows newly raised salaries by 5%  to employees in engineering department
UPDATE employees
SET   salary = salary * 1.05
WHERE  department = 'Engineering';

--showing in enrollments one with status'active'grade is'c'and score is less than 73
SELECT *FROM   enrollments
WHERE  status = 'Active'
AND    grade  = 'C'
AND    score  < 73;

--removes the ones in enrollments with status'active'grade is'c'and score is less than 73
DELETE FROM enrollments
WHERE  status = 'Active'
AND    grade  = 'C'
AND    score  < 73;

--creating view called honor_roll for students with gpa graeter or equal to 3.7 in descending order
CREATE OR REPLACE VIEW honor_roll AS SELECT first_name || ' ' || last_name AS full_name,gpa,enrollment_date
FROM   students
WHERE  gpa >= 3.7
ORDER  BY gpa DESC;

--showing all that are in that created view 'honor_roll'
SELECT * FROM honor_roll;

--shows student name,enrollment_date,gpa and gpa rank from one with high gpa to the one with lower gpa
SELECT first_name || ' ' || last_name AS student_name,enrollment_date,gpa,
RANK() OVER (PARTITION BY enrollment_date 
ORDER BY gpa DESC) AS gpa_rank
FROM   students
ORDER  BY enrollment_date, gpa_rank;







